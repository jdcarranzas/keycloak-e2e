#!/usr/bin/env bash
# Fail if a Keycloak version or an image version of the platform stack is written outside versions.env (KC-04).
# Skips comments, documentation, OPA test fixtures, the inactive legacy workflows and Keycloak's own identifiers (Liquibase changesets, patches).
# Exceptions, one per line with their reason: scripts/check-versions.allow ("<path>|<exact text>  # reason").
set -uo pipefail
cd "$(git rev-parse --show-toplevel)" || exit 1

keycloak='keycloak/keycloak:[0-9]|999\.0\.0-SNAPSHOT|d22c7c58|KC_VERSION='
stack='(^|[^A-Za-z0-9_./-])(postgres|haproxy|axllent/mailpit|shopify/toxiproxy|grafana/k6|zaproxy/zaproxy|aquasec/trivy|prom/prometheus|prom/alertmanager|grafana/grafana|grafana/loki|grafana/alloy|cadvisor/cadvisor|postgres-exporter):(v?[0-9]+\.[0-9]|[0-9]+-alpine|latest)'
comment='^[^:]+:[0-9]+:[[:space:]]*(#|//|--|\*|/\*|<!--)'

hits=$(git grep -nIE "$keycloak|$stack" -- . \
    ':!versions.env' ':!*.md' ':!docs/' ':!platform/legacy-workflows/' ':!*.patch' ':!*.diff' ':!*.json' \
    ':!*.svg' ':!*.dot' ':!*_test.rego' ':!*.sql' ':!.trivyignore' ':!NOTICE' ':!scripts/check-versions.*' \
  | grep -vE "$comment")

allowed=0
if [[ -n "$hits" && -f scripts/check-versions.allow ]]; then
  while IFS='|' read -r path text; do
    [[ -z "$path" || "$path" == \#* ]] && continue
    text="${text%%  #*}"
    before=$(grep -c . <<<"$hits")
    hits=$(grep -vF "$path:" <<<"$hits"; grep -F "$path:" <<<"$hits" | grep -vF -- "$text")
    hits=$(grep . <<<"$hits")
    allowed=$((allowed + before - $(grep -c . <<<"$hits")))
  done < scripts/check-versions.allow
fi

if [[ -n "$hits" ]]; then
  echo "$hits"
  echo "check-versions: FAIL (versions written by hand; use versions.env)"
  exit 1
fi
echo "check-versions: OK ($allowed allowed exceptions)"
