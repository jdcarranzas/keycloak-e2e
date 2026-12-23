#!/usr/bin/env bash
# `just verify-system` (KC-08): the 57 system cases of D3 against a throwaway deployment of the published image.
#
#   verify-system.sh [platform] [pytest args]   Terraform deployment of platform/ as keycloak-verify-prod-* (R2)
#   verify-system.sh plan                       only shows that deployment's Terraform plan; applies nothing
#   verify-system.sh up | down                  leaves that deployment running for another suite (KC-12) and destroys it later
#   verify-system.sh compose [pytest args]      the suite's own compose, as project keycloak-verify-d3 (R4: only the version changes)
#
# Image: KC_IMAGE, or the one prod.tfvars names (R1). Nothing outside keycloak-verify-* is read or changed, and everything
# is destroyed at the end, pass or fail. Results: verification/system/results/<run>/ (not versioned).
# For `up` (KC-12): REALM_JSON (the realm to load), VERIFY_OUT (folder of the logs) and DEPLOYER=ps1, which deploys with
# platform/deploy/deploy.ps1 and the host's Terraform. The passwords stay in .verify/terraform/run.env until `down`.
# Exit: 0 = every case as expected · 1 = an unexpected verdict · 2 = leftovers or other containers changed · 3 = inconclusive.
set -uo pipefail
cd "$(git rev-parse --show-toplevel)" || exit 3
# shellcheck disable=SC1091 # versions.sh only exports the KEY=value lines of versions.env
. scripts/versions.sh
export MSYS_NO_PATHCONV=1

mode=platform
case "${1:-}" in platform | plan | compose | up | down) mode=$1; shift ;; esac
suite=verification/system
run=$(date +%Y%m%d-%H%M%S)-$mode
out=${VERIFY_OUT:-$suite/results/$run}
prefix=keycloak-verify
runner=keycloak-e2e/system-tests:local
py=keycloak-e2e/tools-python:local
state=.verify/terraform            # ignored by git; holds the throwaway passwords while the deployment lives
image=${KC_IMAGE:-$(sed -nE 's/^keycloak_image *= *"([^"]+)".*/\1/p' platform/terraform/environments/prod.tfvars)}
realm=${REALM_JSON:-$suite/deploy/realm/team-f-realm.json}
deployer=${DEPLOYER:-container}
rc=3
started=$SECONDS

say() { echo "verify-system: $*"; }
host() { if command -v cygpath >/dev/null 2>&1; then cygpath -m "$PWD/$1"; else echo "$PWD/$1"; fi; }
# Only what this script creates: the caches of the other suites (keycloak-verify-d1_*, keycloak-verify-d2_*) stay between runs.
own="name=^$prefix-(prod|d3|mailpit|runner)"
mine() { docker ps -aq --filter "$own"; docker network ls -q --filter "$own"; docker volume ls -q --filter "$own"; }
others() { docker ps -a --no-trunc --format '{{.ID}} {{.Names}} {{.State}}' | grep -v " $prefix-" | sort; }

tf() { # terraform in its pinned container, with its own state, data dir and variables; DEPLOYER=ps1: the host's, like deploy.ps1
  if [ "$deployer" = ps1 ]; then
    local data
    data=$(host "$state/workspaces/.terraform-data")   # before `cd`: `host` starts from the current folder
    (cd platform/terraform && TF_DATA_DIR=$data TF_IN_AUTOMATION=1 TF_INPUT=0 \
      TF_VAR_docker_host=npipe:////./pipe/docker_engine terraform "$@")
    return
  fi
  bash scripts/tool.sh -r -w platform/terraform -m "$state:/state" -v /var/run/docker.sock:/var/run/docker.sock \
    -e TF_DATA_DIR=/state/data -e TF_IN_AUTOMATION=1 -e TF_INPUT=0 \
    -e TF_VAR_db_password -e TF_VAR_keycloak_admin_password -e TF_VAR_docker_host=unix:///var/run/docker.sock \
    "$TERRAFORM_IMAGE" "$@"
}
vars=(-var-file=environments/prod.tfvars "-var=project_name=$prefix" "-var=keycloak_image=$image"
  -var=frontend_subnet=172.30.30.0/24 -var=backend_subnet=172.30.31.0/24 -var=keycloak_http_port=18081 -var=lb_stats_port=18405)

in_network() { # one-off container of the runner image inside the deployment's network
  docker run --rm --name "$prefix-runner" --network "$network" --shm-size 1g -e BASE_URL="$base_url" -e MAIL_URL=http://mailpit:8025 \
    -e ADMIN_USER=admin -e ADMIN_PASSWORD -e RESULTS_DIR=/results -e RUN_ID="$run" \
    -v "$(host $suite):/suite:ro" -v "$(host $suite/results):/results" -v "$(host "$realm"):/realm.json:ro" -w /suite/system-tests "$@"
}

deploy_platform() {
  network=$prefix-prod-backend base_url=http://keycloak-lb:8080
  ADMIN_PASSWORD=$(openssl rand -hex 16) TF_VAR_db_password=$(openssl rand -hex 16)
  export ADMIN_PASSWORD TF_VAR_db_password TF_VAR_keycloak_admin_password=$ADMIN_PASSWORD
  mkdir -p "$state/workspaces" || return 1
  local in_state=/state   # the state folder as terraform sees it
  if [ "$deployer" = ps1 ]; then in_state=$(host "$state"); fi
  { declare -p out image deployer ADMIN_PASSWORD TF_VAR_db_password TF_VAR_keycloak_admin_password; } > "$state/run.env"
  tf init -input=false -lockfile=readonly "-backend-config=workspace_dir=$in_state/workspaces" >/dev/null || return 1
  tf workspace new prod >/dev/null || return 1
  tf plan -no-color "${vars[@]}" "-out=$in_state/plan" > "$out/plan.log" || { tail -30 "$out/plan.log"; return 1; }
  tf show -json "$in_state/plan" > "$state/plan.json" || return 1
  bash scripts/tool.sh $py python $suite/scripts/plan_guard.py "$state/plan.json" | tee "$out/plan-guard.txt"
  [ "${PIPESTATUS[0]}" -eq 0 ] || return 1
  [ "$mode" != plan ] || return 0
  if [ "$deployer" = ps1 ]; then
    bash $suite/scripts/deploy-verify.sh "$image" > "$out/apply.log" 2>&1 || { tail -30 "$out/apply.log"; return 1; }
  else
    tf apply -no-color /state/plan > "$out/apply.log" 2>&1 || { tail -30 "$out/apply.log"; return 1; }
  fi
  if [ "$mode" = up ]; then
    # Straight to one replica: importing 1,000 users may outlast the 15 s that the load balancer waits.
    base_url=http://keycloak-1:8080
  else
    # Only for verification: the platform has neither a mail server nor the test realm (R3).
    docker run -d --name $prefix-mailpit --network "$network" --network-alias mailpit "$MAILPIT_IMAGE" >/dev/null || return 1
  fi
  in_network "$runner" python ../scripts/load_realm.py /realm.json http://keycloak-1:8080 http://keycloak-2:8080
}

compose() {
  COMPOSE_PROJECT_NAME=$prefix-d3 KC_IMAGE=$image KC_PORT=28080 MAILPIT_PORT=28025 docker compose -f $suite/docker-compose.yml "$@"
}
deploy_compose() {
  network=$prefix-d3_default base_url=http://keycloak:8080
  export ADMIN_PASSWORD=admin
  compose up -d --wait kc-db mailpit keycloak > "$out/apply.log" 2>&1 || { tail -30 "$out/apply.log"; return 1; }
}

cleanup() {
  trap - EXIT INT TERM
  if [ "$mode" = compose ]; then
    docker logs $prefix-d3-keycloak-1 > "$out/keycloak.log" 2>&1
    compose down -v > "$out/destroy.log" 2>&1
  else
    for c in keycloak-1 keycloak-2 lb; do docker logs $prefix-prod-$c > "$out/$c.log" 2>&1; done
    docker rm -f $prefix-runner $prefix-mailpit >/dev/null 2>&1
    if [ -d "$state/workspaces/prod" ]; then tf destroy -no-color -auto-approve "${vars[@]}" > "$out/destroy.log" 2>&1 || tail -30 "$out/destroy.log"; fi
  fi
  if [ -n "$(mine)" ]; then
    say "LEFTOVERS of $prefix-* (state kept in $state):"; docker ps -a --filter "name=^$prefix-"; rc=2
  else
    # The state is written by the container's root on Linux: delete it from a container too.
    [ -d .verify ] && bash scripts/tool.sh -r --entrypoint rm "$TERRAFORM_IMAGE" -rf /repo/.verify
    say "nothing left of $prefix-*"
  fi
  others > "$out/containers-after.txt"
  if diff "$out/containers-before.txt" "$out/containers-after.txt"; then say "the other containers are the same as before"
  else say "OTHER CONTAINERS CHANGED during the run (diff above)"; rc=2; fi
  say "results in $out, $((SECONDS - started)) s, exit $rc"
  exit $rc
}

if [ "$mode" = down ]; then
  [ -f "$state/run.env" ] || { say "there is no deployment to destroy"; exit 3; }
  # shellcheck disable=SC1091 # written by `up`
  . "$state/run.env"
  export ADMIN_PASSWORD TF_VAR_db_password TF_VAR_keycloak_admin_password
  vars+=("-var=keycloak_image=$image")
  rc=0
  cleanup
fi
if [ -n "$(mine)" ] || [ -d .verify ]; then
  say "$prefix-* resources or .verify/ from another run exist; review and remove them first"; exit 3
fi
mkdir -p "$out"
others > "$out/containers-before.txt"
docker image inspect "$image" >/dev/null 2>&1 || docker pull -q "$image" || { say "INCONCLUSIVE: cannot get $image"; exit 3; }
docker build -q -f tools/python.Dockerfile -t $py . >/dev/null || exit 3
docker build -q -f $suite/docker/system-tests/Dockerfile -t $runner $suite/system-tests >/dev/null || exit 3
{
  echo "run=$run"
  echo "commit=$(git rev-parse HEAD)"
  echo "image=$image"
  echo "image_id=$(docker image inspect "$image" --format '{{.Id}}')"
  echo "image_digest=$(docker image inspect "$image" --format '{{join .RepoDigests " "}}')"
  echo "runner_id=$(docker image inspect $runner --format '{{.Id}}')"
} | tee "$out/environment.txt"

trap cleanup EXIT
trap 'exit 130' INT TERM
case $mode in compose) deploy=deploy_compose ;; *) deploy=deploy_platform ;; esac
if ! $deploy; then say "INCONCLUSIVE: the deployment did not get ready"; exit; fi
if [ "$mode" = plan ]; then rc=0; exit; fi
say "deployed in $((SECONDS - started)) s"
if [ "$mode" = up ]; then trap - EXIT INT TERM; exit 0; fi
t0=$SECONDS
in_network "$runner" pytest -v -rs --junitxml="/results/$run/junit-system.xml" "$@" > "$out/pytest.log" 2>&1
say "suite: $(tail -1 "$out/pytest.log") ($((SECONDS - t0)) s)"
if grep -q '^INCONCLUSO' "$out/veredictos.txt" 2>/dev/null || [ ! -f "$out/junit-system.xml" ]; then
  say "INCONCLUSIVE: the system or the runner was not available"; exit
fi
if bash scripts/tool.sh $py python scripts/junit.py --suite system "$out/junit.xml" "$out/junit-system.xml"; then rc=0; else rc=1; fi
