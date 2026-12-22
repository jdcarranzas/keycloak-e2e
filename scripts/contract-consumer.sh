#!/usr/bin/env bash
# D2 consumer contract (REQ-09) for `just test` (KC-06): vitest with the real keycloak-admin-client, no Keycloak running.
# Fetches the Keycloak sources of the deliveries when they are missing, installs the admin-ui dependencies once into named
# volumes (keycloak-e2e-*), and writes reports/junit-contract.xml. Exit code: vitest's.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
# shellcheck disable=SC1091 # versions.sh only exports the KEY=value lines of versions.env
. scripts/versions.sh
src=${KEYCLOAK_SRC:-.keycloak/src}
marker=$(cat "$src/.git/fetched" 2>/dev/null || true)
# Reuse any fetch of the same commit that includes js/ (a full tree for D1 is not replaced by a sparse one).
if [[ "${marker%% *}" != "$KEYCLOAK_LEGACY_COMMIT" || ! ( "$marker" == *" full=true"* || "$marker" == *" js"* ) ]]; then
  bash scripts/fetch-keycloak.sh "$KEYCLOAK_LEGACY_COMMIT" >/dev/null
fi
mkdir -p reports
docker build -q -f tools/contract.Dockerfile -t keycloak-e2e/tools-contract:local . >/dev/null
k=/workspace/keycloak/js
volumes=(
  -v keycloak-e2e-pnpm-store:/pnpm-store
  -v "keycloak-e2e-nm-root:$k/node_modules"
  -v "keycloak-e2e-nm-admin-ui:$k/apps/admin-ui/node_modules"
  -v "keycloak-e2e-nm-ui-shared:$k/libs/ui-shared/node_modules"
  -v "keycloak-e2e-nm-admin-client:$k/libs/keycloak-admin-client/node_modules"
)
mounts=(-m "$src:/workspace/keycloak" -m verification/integration/contracts:/workspace/integration/contracts -m reports:/reports)
# On Linux the contract runs as the calling user (no root-owned files in the repo): hand the new named volumes to that user.
if ! command -v cygpath >/dev/null 2>&1; then
  bash scripts/tool.sh -r "${mounts[@]}" "${volumes[@]}" --entrypoint chown keycloak-e2e/tools-contract:local \
    "$(id -u):$(id -g)" /pnpm-store "$k/node_modules" "$k/apps/admin-ui/node_modules" "$k/libs/ui-shared/node_modules" \
    "$k/libs/keycloak-admin-client/node_modules"
fi
bash scripts/tool.sh -w "$k" "${mounts[@]}" "${volumes[@]}" keycloak-e2e/tools-contract:local bash -euo pipefail -c '
    pnpm config set store-dir /pnpm-store >/dev/null
    if [ ! -x apps/admin-ui/node_modules/.bin/vitest ]; then
      echo "contract: first run, pnpm install (admin-ui and its workspace dependencies)"
      pnpm install --frozen-lockfile --reporter=silent --filter "@keycloak/keycloak-admin-ui..."
    fi
    if [ ! -f libs/keycloak-admin-client/src/generated/adminClient.ts ]; then
      echo "contract: first run, kiota generate (keycloak-admin-client/src/generated)"
      pnpm --filter "@keycloak/keycloak-admin-client" run generate:openapi
    fi
    cd apps/admin-ui
    node_modules/.bin/vitest run --config /workspace/integration/contracts/consumer/vitest.config.mjs \
      --reporter=default --reporter=junit --outputFile.junit=/reports/junit-contract.xml'
