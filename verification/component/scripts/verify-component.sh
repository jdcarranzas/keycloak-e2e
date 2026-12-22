#!/usr/bin/env bash
# `just verify-component` (KC-10): the component suites of D1 on the sources of the release that is deployed. Replaces run-tests.ps1.
#
#   verify-component.sh [TIER ...]   datos logica api pit ui (default: all). The three groups run at the same time:
#                                    datos (SQL) | logica, api, pit (Maven) | ui (vitest)
#   verify-component.sh db-up        only the database with the schema, for the experiment scripts
#   verify-component.sh db-down      removes it
#   KEEP_DB=1                        use the database as it is: do not create, repair or remove it
#
# It tests the SOURCES of KEYCLOAK_COMMIT, not the published image. Only `services` is compiled; the other Keycloak modules are
# the official artifacts of the same release from Maven Central (ADR-0003).
# Caches kept between runs: Maven and pnpm volumes. Results: verification/component/results/<run>/ (not versioned).
# Exit: 0 = every case PASS · 1 = a FAIL · 2 = ERROR: no verdict, leftovers or other containers changed.
set -uo pipefail
cd "$(git rev-parse --show-toplevel)/verification/component" || exit 2
# shellcheck disable=SC1091 # own file
. scripts/entorno.sh

py=keycloak-e2e/tools-python:local
prefix=$COMPOSE_PROJECT_NAME
rc=0

say() { echo "verify-component: $*"; }
worst() { [ "$1" -le "$rc" ] || rc=$1; }
others() { docker ps -a --no-trunc --format '{{.ID}} {{.Names}} {{.State}}' | grep -v " $prefix-" | sort; }
db_up() {
  docker compose up -d kc-db && docker compose run --rm --name "$prefix-schema" kc-schema || return 1
  for _ in $(seq 1 60); do
    [ "$(docker inspect -f '{{.State.Health.Status}}' "$prefix-kc-db-1")" = healthy ] &&
      { docker compose run --rm --no-deps --name "$prefix-check" schema-check; return; }
    sleep 1
  done
  return 1
}
db_down() { docker compose down && docker volume rm "${prefix}_kc-db-data"; }

case "${1:-}" in
  db-up) db_up; exit ;;
  db-down) db_down; exit ;;
esac
tiers=("$@")
[ $# -gt 0 ] || tiers=(datos logica api pit ui)
for t in "${tiers[@]}"; do
  case $t in datos | logica | api | pit | ui) ;; *) say "unknown tier: $t"; exit 2 ;; esac
done
has() { [[ " ${tiers[*]} " == *" $1 "* ]]; }

run=$(date +%Y%m%d-%H%M%S)
out=results/$run
mkdir -p "$out"
others > "$out/before.txt"

cleanup() {
  trap - EXIT INT TERM
  docker rm -f "$prefix-sql" "$prefix-java" "$prefix-ui" "$prefix-schema" "$prefix-check" >/dev/null 2>&1
  if [ -z "${KEEP_DB:-}" ]; then
    has datos && db_down >/dev/null 2>&1
    docker network rm "${prefix}_default" >/dev/null 2>&1
    [ -z "$(docker ps -aq --filter "name=^$prefix-"; docker volume ls -q --filter "name=^${prefix}_kc-db-data$")" ] || { say "LEFTOVERS of $prefix"; worst 2; }
  fi
  others > "$out/after.txt"
  if diff "$out/before.txt" "$out/after.txt"; then say "the other containers are the same as before"
  else say "OTHER CONTAINERS CHANGED during the run (diff above)"; worst 2; fi
  say "results in verification/component/$out, $SECONDS s, exit $rc"
  exit "$rc"
}
trap cleanup EXIT
trap 'worst 2; exit' INT TERM

version=${KEYCLOAK_IMAGE#*:}
version=${version%%@*}
if [ "${tiers[*]}" != datos ]; then
  bash ../../scripts/fetch-keycloak.sh "$KEYCLOAK_COMMIT" > "$out/fetch.log" 2>&1 || { tail "$out/fetch.log"; say "ERROR: cannot get the sources"; worst 2; exit; }
  grep -q "<version>$version</version>" "$KEYCLOAK_SRC/services/pom.xml" ||
    { say "ERROR: the sources are not $version, the version of KEYCLOAK_IMAGE"; worst 2; exit; }
fi
docker build -q -f ../../tools/python.Dockerfile -t $py ../.. >/dev/null || { worst 2; exit; }
{
  echo "run=$run"
  echo "commit=$(git rev-parse HEAD)"
  echo "keycloak=$version sources $KEYCLOAK_COMMIT (not the published image)"
  echo "tiers=${tiers[*]}"
} | tee "$out/environment.txt"

datos() {
  [ -n "${KEEP_DB:-}" ] || db_up > "$out/datos-schema.log" 2>&1 || return 2
  docker compose run --rm --no-deps --name "$prefix-sql" sql-tests > "$out/datos.log" 2>&1
}
java() { # -C: a missing or wrong checksum of a downloaded artifact is an error
  local classes=() code=0
  has logica && classes+=(OrganizationMemberValidatorTest)
  has api && classes+=(OrganizationsResourceTest OrganizationResourceTest OrganizationsResourceAliasTest)
  if [ ${#classes[@]} -gt 0 ]; then
    docker compose run --rm --name "$prefix-java" java-tests test "$(IFS=,; echo "${classes[*]}")" -C -Psq-adecuacion > "$out/java.log" 2>&1 || code=$?
    cp -r "$KEYCLOAK_SRC/services/target/surefire-reports" "$out/surefire"
    cp -r "$KEYCLOAK_SRC/services/target/site/jacoco" "$out/jacoco"
  fi
  if has pit; then
    rm -rf "$KEYCLOAK_SRC/services/target/pit-reports" 2>/dev/null
    docker compose run --rm --name "$prefix-java" java-tests pit -C > "$out/pit.log" 2>&1; echo $? > "$out/pit.exit"
    cp -r "$KEYCLOAK_SRC/services/target/pit-reports" "$out/pit"
  fi
  docker compose run --rm --name "$prefix-java" java-tests origen "$version" > "$out/origen-maven.txt" 2>&1; echo $? > "$out/origen.exit"
  return $code
}
ui() {
  docker compose build ui-tests > "$out/ui-build.log" 2>&1 || { sleep 10; docker compose build ui-tests >> "$out/ui-build.log" 2>&1; } || return 2
  docker compose run --rm --name "$prefix-ui" ui-tests test src/organizations/DetailOrganization.test.tsx \
    --reporter=junit --outputFile.junit="/results/$run/ui-junit.xml" > "$out/ui.log" 2>&1
}
timed() { local t0=$SECONDS; "$1"; echo $? > "$out/$1.exit"; say "$1: $((SECONDS - t0)) s"; }
group() { if [ "$1" = java ]; then has logica || has api || has pit; else has "$1"; fi; }
for g in datos java ui; do if group $g; then timed $g & fi; done
wait

bash ../../scripts/tool.sh -w verification/component $py python scripts/veredictos.py "$out" "${tiers[@]}"
worst $?
mkdir -p results/latest && cp "$out/resumen.txt" results/latest/
