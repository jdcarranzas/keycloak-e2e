#!/usr/bin/env bash
# platform/deploy/deploy.ps1 pointed at the throwaway deployment (KC-12). Reads its passwords from .verify/terraform/run.env.
#   deploy-verify.sh IMAGE [name=value ...]          the extra ones are Terraform variables
#   deploy-verify.sh --plan IMAGE [name=value ...]   the same variables, only to check that they replace the two replicas (QS-4)
# Each line of the output carries the time (UTC), to match it with the logs of the load balancer and the replicas.
set -uo pipefail
export TZ=UTC
cd "$(git rev-parse --show-toplevel)" || exit 3
# shellcheck disable=SC1091 # written by verify-system.sh
. .verify/terraform/run.env
export TF_VAR_db_password TF_VAR_keycloak_admin_password
plan=; [ "$1" = --plan ] && { plan=1; shift; }
image=$1; shift
extra=lb_stats_port=18405,frontend_subnet=172.30.30.0/24,backend_subnet=172.30.31.0/24
for v in "$@"; do extra+=",$v"; done
root=$(cygpath -m "$PWD" 2>/dev/null || pwd)
if [ -n "$plan" ]; then
  state=$root/.verify/terraform
  export TF_DATA_DIR=$state/workspaces/.terraform-data TF_VAR_docker_host=npipe:////./pipe/docker_engine
  cd platform/terraform || exit 3
  IFS=, read -ra vars <<< "$extra"
  terraform plan -no-color -input=false -var-file=environments/prod.tfvars -var=project_name=keycloak-verify \
    -var=keycloak_http_port=18081 "-var=keycloak_image=$image" "${vars[@]/#/-var=}" "-out=$state/change" || exit 3
  terraform show -json "$state/change" > "$state/change.json" || exit 3
  cd "$root" && bash scripts/tool.sh keycloak-e2e/tools-python:local python verification/system/scripts/plan_guard.py \
    .verify/terraform/change.json --replicas
  exit
fi
command="& '$root/platform/deploy/deploy.ps1' -Environment prod -ProjectName keycloak-verify -HttpPort 18081 -Image '$image'"
command+=" -StateDir '$root/.verify/terraform/workspaces' -TerraformVars ('$extra' -split ',')"
pwsh -NoProfile -Command "\$ErrorActionPreference='Stop'; $command" 2>&1 |
  while IFS= read -r line; do printf '%(%H:%M:%S)T %s\n' -1 "$line"; done
