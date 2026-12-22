#!/usr/bin/env bash
# QS-5 (KC-12): the two integrations of D4, each on a clean system. The verdict of each one is that of integrar.py.
#   bash quality/qs-5/correr.sh
# Exit: 0 if both are measured (the guide is expected to FAIL: see the summaries) · 3 INCONCLUSO.
set -uo pipefail
. "$(git rev-parse --show-toplevel)/scripts/versions.sh"   # versions.env (KC-04)
cd "$(dirname "$0")/../.." || exit 1
# shellcheck disable=SC1091 # functions of the system under test
. scripts/objetivo.sh
# shellcheck disable=SC2034 # used by the functions of objetivo.sh
COMPOSE=(-f docker-compose.yml)
FECHA=$(date +%Y%m%d-%H%M%S)
final=0
for caso in "portal-b2b guia" "facturacion propio"; do
  read -r app modo <<< "$caso"
  OUT="results/qs-5/$FECHA-$app-$modo"
  mkdir -p "$OUT"
  desplegar "$OUT" || { echo "el sistema no arrancó: INCONCLUSO"; exit 3; }
  bash scripts/entorno.sh > "$OUT/entorno.txt"
  python quality/qs-5/integrar.py "$app" "$modo" "$OUT"
  [[ $? == 3 ]] && final=3
done
bajar > "$OUT/retiro.log" 2>&1 || { cat "$OUT/retiro.log"; final=3; }
echo "Resultados: results/qs-5/$FECHA-* (exit $final)"; exit $final
