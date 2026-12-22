#!/usr/bin/env bash
# Fail if a script or compose file still points at the vendored layout of the source repos
# (../keycloak, ../deliveryN, /deliveryN). Keycloak sources come from scripts/fetch-keycloak.sh.
set -uo pipefail
cd "$(git rev-parse --show-toplevel)" || exit 1
if git grep -nE '\.\.[/\\](keycloak|delivery)|[/\\]delivery[0-9]' -- \
    '*.sh' '*.ps1' '*.py' '*docker-compose*.yml' '*Dockerfile' 'verification/integration/docker/it/pw-install' \
    ':!scripts/check-paths.sh'; then
  echo "check-paths: FAIL (old source-repo paths above)"; exit 1
fi
echo "check-paths: OK"
