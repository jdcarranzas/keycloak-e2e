#!/usr/bin/env bash
# KC-12: one measurement of the published image, isolated as keycloak-verify-*. One at a time, never on GitHub runners.
#   bash scripts/medir.sh compose    quality/qs-1/correr.sh qs-2 base      # D4's compose, as project keycloak-verify-d4
#   bash scripts/medir.sh plataforma quality/qs-1/correr.sh qs-2 base      # platform/, as keycloak-verify-prod-*
# Before: load of the machine (scripts/carga.py stops it) and the other containers. After: destroys what is left and compares.
# Exit: that of the scenario (0 PASS, 1 FAIL, 3 INCONCLUSO) · 2 = leftovers, or other containers changed.
set -uo pipefail
. "$(git rev-parse --show-toplevel)/scripts/versions.sh"   # versions.env (KC-04)
cd "$(dirname "$0")/.." || exit 1
case ${1:-} in
  compose) export COMPOSE_PROJECT_NAME=keycloak-verify-d4 IMAGEN_QS6=keycloak-verify-qs6 ;;
  plataforma) export PLATAFORMA=1 ;;
  *) echo "uso: medir.sh compose|plataforma <script> [argumentos]"; exit 3 ;;
esac
shift
[[ -z ${GITHUB_ACTIONS:-} ]] || { echo "las mediciones no corren en GitHub (R8)"; exit 3; }
# KC_IMAGE only for a control with another image (e.g. that of the deliveries).
KC_IMAGE=${KC_IMAGE:-$(sed -nE 's/^keycloak_image *= *"([^"]+)".*/\1/p' ../../platform/terraform/environments/prod.tfvars)}
export KC_IMAGE
# shellcheck disable=SC1091 # functions of the system under test
. scripts/objetivo.sh
# shellcheck disable=SC2034 # used by the functions of objetivo.sh
COMPOSE=(-f docker-compose.yml)
ajenos() { docker ps -a --no-trunc --format '{{.ID}} {{.Names}} {{.State}}' | grep -v ' keycloak-verify-' | sort; }
# the caches of the other suites (keycloak-verify-d1_*, keycloak-verify-d2_*) stay between runs
propios() { docker ps -aq --filter "name=^$PREFIJO"; docker network ls -q --filter "name=^$PREFIJO"; docker volume ls -q --filter "name=^$PREFIJO"; }

registro=results/medir/$(date +%Y%m%d-%H%M%S)
mkdir -p "$registro"
exec > >(tee "$registro/salida.log") 2>&1
echo "medir: $PREFIJO, $KC_IMAGE, $*"
[[ -z $(propios) ]] || { echo "quedan recursos $PREFIJO de otra corrida: revisarlos primero"; exit 3; }
python scripts/carga.py "$registro/carga.txt" || { echo "carga ajena: no se mide"; exit 3; }
ajenos > "$registro/ajenos-antes.txt"
inicio=$SECONDS
bash "$@"; rc=$?
[[ -z $(propios) ]] || bajar > "$registro/retiro.log" 2>&1
[[ -z $(propios) ]] || { echo "QUEDAN recursos $PREFIJO"; rc=2; }
ajenos > "$registro/ajenos-despues.txt"
diff "$registro/ajenos-antes.txt" "$registro/ajenos-despues.txt" || { echo "CAMBIARON contenedores ajenos (arriba)"; rc=2; }
echo "medir: exit $rc en $((SECONDS - inicio)) s; $registro"
exit $rc
