#!/usr/bin/env bash
# `just verify-integration` (KC-09): the D2 suites with Testcontainers against the published image. Replaces run-tests.ps1.
#
#   verify-integration.sh [SUITE ...]      req00 s1 s3 s4 s2 flujos (default: all). The consumer side of S2 runs in `just test`.
#   verify-integration.sh smoke            the fixed subset of every PR: the methods with @Tag("pr") of S1 and S3
#   EXPERIMENT=E1.2 verify-integration.sh s1       with an injected defect (support/Experiments.java)
#
# Image: KC_IMAGE, or the one prod.tfvars names (R1). Each suite creates its containers with random names and ports and removes them.
# Compose only hosts the runner, as project keycloak-verify-d2; its volumes (Maven, Chromium) are caches and stay.
# Results: verification/integration/results/<run>/ (not versioned).
# Exit: 0 = every case as expected · 1 = an unexpected verdict · 2 = ERROR: inconclusive, leftovers or other containers changed.
set -uo pipefail
cd "$(git rev-parse --show-toplevel)" || exit 2
# shellcheck disable=SC1091 # versions.sh only exports the KEY=value lines of versions.env
. scripts/versions.sh
export MSYS_NO_PATHCONV=1

py=keycloak-e2e/tools-python:local
dir=verification/integration
run=$(date +%Y%m%d-%H%M%S)
out=$dir/results/$run
experiment=${EXPERIMENT:-}
KC_IMAGE=${KC_IMAGE:-$(sed -nE 's/^keycloak_image *= *"([^"]+)".*/\1/p' platform/terraform/environments/prod.tfvars)}
# KEYCLOAK_SRC: only the historic image needs the sources; without this the mount would create an empty .keycloak/src.
export KC_IMAGE IT_IMAGE=keycloak-e2e/integration-tests:local KEYCLOAK_SRC=.
rc=0

say() { echo "verify-integration: $*"; }
worst() { [ "$1" -le "$rc" ] || rc=$1; }
compose() { docker compose -p keycloak-verify-d2 -f $dir/docker-compose.yml "$@"; }
others() { docker ps -a --no-trunc --format '{{.ID}} {{.Names}} {{.State}}' | sort; docker network ls --format '{{.Name}}' | sort; }
wait_clean() { # Ryuk removes what a dead JVM left in about 10 s
  for _ in $(seq 1 30); do others > "$out/after.txt"; cmp -s "$out/before.txt" "$out/after.txt" && return 0; sleep 2; done
  return 1
}

cleanup() {
  trap - EXIT INT TERM
  docker rm -f keycloak-verify-d2-it >/dev/null 2>&1
  compose down >/dev/null 2>&1
  if wait_clean; then say "nothing left, the other containers are the same as before"
  else say "LEFTOVERS or other containers changed:"; diff "$out/before.txt" "$out/after.txt"; worst 2; fi
  say "results in $out, $SECONDS s, exit $rc"
  exit "$rc"
}

suites=("$@")
[ $# -gt 0 ] || suites=(req00 s1 s3 s4 s2 flujos)
for s in "${suites[@]}"; do
  case $s in req00 | s1 | s2 | s3 | s4 | flujos | smoke) ;; *) say "unknown suite: $s"; exit 2 ;; esac
done
mkdir -p "$out"
others > "$out/before.txt"
docker image inspect "$KC_IMAGE" >/dev/null 2>&1 || docker pull -q "$KC_IMAGE" || { say "INCONCLUSIVE: cannot get $KC_IMAGE"; exit 2; }
docker build -q -f tools/python.Dockerfile -t $py . >/dev/null || exit 2
# Its build downloads from apt and Maven Central: one retry for a network cut. The tests are never retried.
build() { docker build --progress plain -t $IT_IMAGE $dir/docker/it >> "$out/build.log" 2>&1; }
build || { say "runner build failed, trying once more"; sleep 10; build; } ||
  { tail -40 "$out/build.log"; say "INCONCLUSIVE: cannot build the runner"; exit 2; }
{
  echo "run=$run"
  echo "commit=$(git rev-parse HEAD)"
  echo "image=$KC_IMAGE"
  echo "image_id=$(docker image inspect "$KC_IMAGE" --format '{{.Id}}')"
  echo "image_digest=$(docker image inspect "$KC_IMAGE" --format '{{join .RepoDigests " "}}')"
  echo "experiment=$experiment"
} | tee "$out/environment.txt"

trap cleanup EXIT
trap 'worst 2; exit' INT TERM
compose run --rm --name keycloak-verify-d2-it it pw-install > "$out/pw-install.log" 2>&1 || { tail -20 "$out/pw-install.log"; worst 2; exit; }
for s in "${suites[@]}"; do
  t0=$SECONDS
  folder=$out/$s${experiment:+-$experiment}
  mkdir -p "$folder"
  tag=$s
  [ "$s" != smoke ] || tag="pr"   # the tag "smoke" belongs to SM-1..SM-3, which only test the harness
  compose run --rm --name keycloak-verify-d2-it it mvn -B test -Dgroups="$tag" -Dsuite="$run" -Drun.id="$s" -Dexperiment="$experiment" \
    -Dsurefire.reports="/workspace/integration/results/$run/$(basename "$folder")/surefire" > "$folder/mvn.log" 2>&1
  bash scripts/tool.sh $py python $dir/scripts/verdicts.py "$s" $? "$folder"
  worst $?
  [ ! -f "$folder/junit-surefire.xml" ] ||
    bash scripts/tool.sh $py python scripts/junit.py --suite "integration-$s" "$folder/junit.xml" "$folder/junit-surefire.xml" || worst 1
  say "$s: $((SECONDS - t0)) s"
done
