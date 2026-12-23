#!/usr/bin/env bash
# KC-13a: only the attribute of QS-6 (4 cases, the last one with 256 characters), on the image of KC_IMAGE and with new data.
#   KC_IMAGE=<image> bash scripts/medir.sh compose quality/qs-6/atributo.sh
# Exit: 0 = 4 of 4 · 1 = a case fails · 3 INCONCLUSO.
set -uo pipefail
. "$(git rev-parse --show-toplevel)/scripts/versions.sh"   # versions.env (KC-04)
cd "$(dirname "$0")/../.." || exit 1
# shellcheck disable=SC1091 # functions of the system under test
. scripts/objetivo.sh
# shellcheck disable=SC2034 # used by the functions of objetivo.sh
COMPOSE=(-f docker-compose.yml)
OUT="results/qs-6/$(date +%Y%m%d-%H%M%S)-atributo"
mkdir -p "$OUT"
desplegar "$OUT" || { echo "el sistema no arrancó: INCONCLUSO"; exit 3; }
bash scripts/entorno.sh > "$OUT/entorno.txt"
k6 -e CAMPO=telefonoContacto -e COMO=atributo k6 run qs-6/campo-nuevo.js > "$OUT/k6.log" 2>&1; rc=$?
compose logs keycloak --no-log-prefix > "$OUT/keycloak.log" 2>&1
grep -E '(crear|editar)[^:]*: [0-9]{3}' "$OUT/k6.log" | cut -c1-300
grep -m1 -oE 'ERROR: value too long[^"\\]*' "$OUT/keycloak.log"
bajar > "$OUT/retiro.log" 2>&1
case $rc in 0) final=0 ;; 99) final=1 ;; *) final=3 ;; esac   # 99 = k6: threshold not met
echo "Resultados: $OUT (exit $final)"; exit $final
