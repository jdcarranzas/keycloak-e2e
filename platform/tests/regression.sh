#!/usr/bin/env bash
# `just regression` (KC-06): deterministic platform checks that need no deployment and no particular hardware.
#   1. terraform plan of dev and prod (state in a throwaway container) + OPA policies with conftest
#   2. promtool check config/rules, amtool, Loki, Alloy, Grafana dashboards, compose files
#   3. negative checks: an extra published port and a broken alert rule must be caught (the gates are not decorative)
#   4. metrics.extra.json (STANDARD §9)
# The plan talks to the local Docker daemon only to configure the provider: it creates nothing, and the state lives in the
# container's /tmp. Your own Terraform state and containers are not read or touched.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
# shellcheck disable=SC1091 # versions.sh only exports the KEY=value lines of versions.env
. scripts/versions.sh
tool="bash scripts/tool.sh"
py=keycloak-e2e/tools-python:local
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
O=platform/observability P=platform/observability/prometheus
negatives=0
ok() { echo "regression: ok   $*"; }
fail() { echo "regression: FAIL $*" >&2; exit 1; }

# --- 1. Terraform plan + OPA -------------------------------------------------------------------------------------------
plan_json() { # $1 = environment; prints `terraform show -json` of the plan
  # shellcheck disable=SC2016 # the script is expanded by sh inside the terraform container, not here
  $tool -r -v /var/run/docker.sock:/var/run/docker.sock -e TF_IN_AUTOMATION=1 -e TF_INPUT=0 \
    -e "TF_VAR_db_password=plan-only-$RANDOM$RANDOM" -e "TF_VAR_keycloak_admin_password=plan-only-$RANDOM$RANDOM" \
    --entrypoint sh "$TERRAFORM_IMAGE" -euc '
      mkdir -p /tmp/w/platform && cp /repo/versions.env /tmp/w/ && cp -r /repo/platform/terraform /repo/platform/image /tmp/w/platform/
      cd /tmp/w/platform/terraform && rm -rf .terraform terraform.tfstate.d
      terraform init -input=false -lockfile=readonly -backend-config=workspace_dir=/tmp/state >/dev/null
      terraform workspace new "$1" >/dev/null
      terraform plan -input=false -no-color -lock=false -var-file="environments/$1.tfvars" -out=/tmp/plan >/tmp/plan.log \
        || { cat /tmp/plan.log >&2; exit 1; }
      terraform show -json /tmp/plan' sh "$1"
}
for env in dev prod; do
  plan_json "$env" > "$work/plan-$env.json"
  n=$($tool -m "$work:/w" $py python -c "import json,sys; print(len(json.load(open(sys.argv[1]))['resource_changes']))" "/w/plan-$env.json")
  $tool -m "$work:/w" -w platform/terraform/policy "$CONFTEST_IMAGE" test "/w/plan-$env.json" --policy . --no-color >/dev/null \
    || { $tool -m "$work:/w" -w platform/terraform/policy "$CONFTEST_IMAGE" test "/w/plan-$env.json" --policy . --no-color; fail "OPA policies on the $env plan"; }
  ok "terraform plan $env ($n resource changes) passes the OPA policies"
done

# --- 2. Observability configuration ------------------------------------------------------------------------------------
$tool --entrypoint promtool "$PROMETHEUS_IMAGE" check config --syntax-only $P/prometheus.yml >/dev/null && ok "promtool check config"
$tool --entrypoint promtool "$PROMETHEUS_IMAGE" check rules $P/rules/slo-recording.yml $P/rules/slo-alertas.yml >/dev/null && ok "promtool check rules"
$tool --entrypoint amtool "$ALERTMANAGER_IMAGE" check-config $O/alertmanager/alertmanager.yml >/dev/null && ok "amtool check-config"
$tool "$LOKI_IMAGE" -config.file=$O/loki/loki.yml -verify-config && ok "loki -verify-config"
$tool "$ALLOY_IMAGE" fmt $O/alloy/config.alloy >/dev/null && $tool "$ALLOY_IMAGE" validate $O/alloy/config.alloy && ok "alloy fmt + validate"
$tool $py python platform/tests/dashboards.py $P/rules/slo-recording.yml $O/grafana/dashboards/*.json >/dev/null && ok "grafana dashboards"
(cd platform && docker compose --env-file ../versions.env --env-file .env.example config -q) && ok "platform compose"
(cd platform && docker compose --env-file ../versions.env --env-file .env.example -f observability/docker-compose.yml config -q) \
  && ok "observability compose"

# --- 3. Negative checks: the gates must catch these --------------------------------------------------------------------
# 3a. A Keycloak replica (tier compute) publishes a port on 0.0.0.0.
$tool -m "$work:/w" $py python -c '
import json, sys
plan = json.load(open(sys.argv[1]))
rc = next(r for r in plan["resource_changes"] if r["type"] == "docker_container" and r["name"] == "keycloak")
rc["change"]["after"]["ports"] = [{"internal": 8080, "external": 18080, "ip": "0.0.0.0", "protocol": "tcp"}]
json.dump(plan, open(sys.argv[2], "w"))' /w/plan-prod.json /w/plan-extra-port.json
if out=$($tool -m "$work:/w" -w platform/terraform/policy "$CONFTEST_IMAGE" test /w/plan-extra-port.json --policy . --no-color 2>&1); then
  fail "a plan with an extra published port passed the OPA policies"
fi
grep -q "no publica puertos" <<<"$out" || fail "extra port rejected, but not by the compute-tier rule: $out"
ok "negative: extra published port on a replica is rejected ($(grep -c FAIL <<<"$out") denies)"; negatives=$((negatives + 1))

# 3b. Broken alert rules: the fast availability threshold (14.4x -> 144x) and the wait of the slow alerts (15m -> 4h).
#     With constant degradation the 1x window fires whenever the 3x one does, so a threshold change in only one of the
#     slow windows is not observable by these cases (docs: KC-06 PR).
for mutation in 's/> (14.4 \* 0.005)/> (144 * 0.005)/' 's/for: 15m/for: 4h/'; do
  mkdir -p "$work/prom/rules" "$work/prom/tests"
  cp $P/rules/slo-recording.yml "$work/prom/rules/"
  sed "$mutation" $P/rules/slo-alertas.yml > "$work/prom/rules/slo-alertas.yml"
  cp $P/tests/slo-alertas.test.yml "$work/prom/tests/"
  cmp -s $P/rules/slo-alertas.yml "$work/prom/rules/slo-alertas.yml" && fail "mutation did not change the rules: $mutation"
  if $tool -m "$work/prom:/prom" -w /prom --entrypoint promtool "$PROMETHEUS_IMAGE" test rules tests/slo-alertas.test.yml >/dev/null 2>&1; then
    fail "promtool tests still pass with a broken rule: $mutation"
  fi
  ok "negative: promtool tests fail with a broken rule ($mutation)"; negatives=$((negatives + 1))
done

# 3c. deploy.ps1 with fake docker and terraform: an isolated deployment never names the real one (KC-12).
$tool keycloak-e2e/tools-pwsh:local pwsh -NoProfile -File platform/tests/deploy_isolation.ps1 && ok "deploy.ps1 isolation"

# 3d. The GameDay drill refuses any target that is not keycloak-verify-* (KC-16).
$tool $py python platform/gameday/drill.py --self-test && ok "GameDay drill self-test"

# --- 4. metrics.extra.json ---------------------------------------------------------------------------------------------
$tool -m "$work:/w" $py python platform/tests/metrics_extra.py "$negatives" /w/plan-prod.json && ok "metrics.extra.json written"
