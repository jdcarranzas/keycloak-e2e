#!/usr/bin/env bash
# REQ-06 · Verifica que el runner (verify-component.sh) detecta una falla en cada tier y una BD caída.
# Para cada experimento: inyecta UNA falla, ejecuta el runner completo y revierte. Desde la raíz del repo:
#   bash verification/component/scripts/verificar-runner.sh [R-1 R-2 ...] > verification/component/results/runner-fallas-inyectadas.txt 2>&1
# Antes: bash verification/component/scripts/verify-component.sh db-up; al terminar, db-down.
# Sin argumentos ejecuta todos los experimentos; con argumentos, solo los indicados.
set -uo pipefail
# shellcheck disable=SC1091 # own file
. "$(git rev-parse --show-toplevel)/verification/component/scripts/entorno.sh"   # isolated project and sources (KC-10)
root=$(git rev-parse --show-toplevel)
KC="$KEYCLOAK_SRC"  # scripts/fetch-keycloak.sh
d1="$root/verification/component"; S="$d1/scripts"; M="$S/mutaciones"
cd "$d1" || exit 1

runner() {
  KEEP_DB=1 bash scripts/verify-component.sh datos logica api ui 2>&1 | grep -E "^(FAIL|ERROR)|^===|exit [0-9]" | head -60
  echo "# exit code del runner: ${PIPESTATUS[0]}"
}
psqlx() { docker compose exec -T kc-db psql -U keycloak -d keycloak -c "$1" 2>&1; }
want() { [[ $# -eq 0 ]] && return 0; [[ " ${SEL} " == *" $1 "* || -z "${SEL}" ]]; }
SEL="$*"

if want R-1; then
echo "##### R-1 tier datos: ALTER TABLE org DROP CONSTRAINT uk_org_name  ($(date -Iseconds))"
psqlx "ALTER TABLE org DROP CONSTRAINT uk_org_name"
runner
echo "## revertir"; psqlx "ALTER TABLE org ADD CONSTRAINT uk_org_name UNIQUE (realm_id, name)"
echo

fi
if want R-2; then
echo "##### R-2 tier logica: E-L1 (comparación de dominio invertida)"
bash "$S/inyectar-falla.sh" R-2 services/src/main/java/org/keycloak/organization/validator/OrganizationMemberValidator.java - "$M/E-L1-invertir-comparacion-dominio.py" runner
echo

fi
if want R-3; then
echo "##### R-3 tier api: E-A1 (sin requireManage en delete)"
bash "$S/inyectar-falla.sh" R-3 services/src/main/java/org/keycloak/organization/admin/resource/OrganizationResource.java - "$M/E-A1-quitar-requireManage-delete.py" runner
echo

fi
if want R-4; then
echo "##### R-4 tier ui: E-U1 (sin try/catch en save)"
bash "$S/inyectar-falla.sh" R-4 js/apps/admin-ui/src/organizations/DetailOrganization.tsx - "$M/E-U1-quitar-try-catch-save.py" runner
echo

fi
if want R-5; then
echo "##### R-5 kc-db apagada: docker compose stop kc-db  ($(date -Iseconds))"
docker compose stop kc-db 2>&1
runner
echo "## revertir: docker compose start kc-db"
docker compose start kc-db 2>&1
# shellcheck disable=SC2034 # retry counter; only the number of attempts matters
for i in $(seq 1 60); do
  st=$(docker inspect -f '{{.State.Health.Status}}' keycloak-verify-d1-kc-db-1 2>/dev/null)
  [[ "$st" == "healthy" ]] && { echo "kc-db: $st"; break; }; sleep 2
done
echo
fi
echo "##### Estado final: git status del código de producción (vacío = intacto)"
git -C "$KC" status --porcelain services/src/main js/apps/admin-ui/src/organizations/DetailOrganization.tsx
echo "(fin $(date -Iseconds))"
