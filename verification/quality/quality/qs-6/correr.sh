#!/usr/bin/env bash
# QS-6 on 26.8.4 (KC-12): the three trials of D4 and D4-H4, on the compose only (the scenario does not depend on the topology).
#   KEYCLOAK_SRC=<sources of 26.8.4> bash quality/qs-6/correr.sh      # the derived images are built first, from the patches
# Exit: 0 if everything is measured (see the summary) · 3 INCONCLUSO.
set -uo pipefail
. "$(git rev-parse --show-toplevel)/scripts/versions.sh"   # versions.env (KC-04)
cd "$(dirname "$0")/../.." || exit 1
# shellcheck disable=SC1091 # functions of the system under test
. scripts/objetivo.sh
# shellcheck disable=SC2034 # used by the functions of objetivo.sh
COMPOSE=(-f docker-compose.yml)
BASE=${KC_IMAGE:?the image under test}
OUT="results/qs-6/$(date +%Y%m%d-%H%M%S)"
mkdir -p "$OUT"
casos() { # casos <name> <script> [-e ...]: 0 = 4 of 4
  local nombre=$1 guion=$2; shift 2
  k6 "$@" k6 run "qs-6/$guion" > "$OUT/$nombre.log" 2>&1
  local rc=$? veredicto=INCONCLUSO
  case $rc in 0) veredicto="los casos pasan" ;; 99) veredicto="algún caso falla" ;; esac   # 99 = k6: threshold not met
  echo "$nombre | $veredicto | $(grep -oE '(crear|editar)[^:]*: [0-9]{3}' "$OUT/$nombre.log" | tr '\n' ';')" | tee -a "$OUT/resumen.txt"
}
desde_cero() { mkdir -p "$OUT/$1"; desplegar "$OUT/$1" || { echo "el sistema no arrancó: INCONCLUSO"; exit 3; }; bash scripts/entorno.sh > "$OUT/$1/entorno.txt"; }

for ensayo in ensayo-1 ensayo-2-26.8.4; do
  KC_IMAGE=$BASE bash experiments/qs-6/construir.sh "$ensayo" > "$OUT/construir-$ensayo.log" 2>&1 ||
    { tail -20 "$OUT/construir-$ensayo.log"; echo "la imagen derivada no se construyó: INCONCLUSO"; exit 3; }
done

desde_cero base
casos "sin cambio, regla del nombre" limites-nombre.js
casos "táctica, atributo telefonoContacto" campo-nuevo.js -e CAMPO=telefonoContacto -e COMO=atributo
# D4-H4: the image with the new column, over the database that the image without it has just created.
export KC_IMAGE=${IMAGEN_QS6:-team-f/keycloak:qs-6}-ensayo-2-26.8.4
compose up -d --wait > "$OUT/bd-existente.log" 2>&1; echo "D4-H4: arranque sobre la BD existente, exit $?" | tee -a "$OUT/resumen.txt"
casos "ensayo 2, BD existente (D4-H4)" campo-nuevo.js -e CAMPO=contactEmail
compose logs keycloak --no-log-prefix > "$OUT/bd-existente-keycloak.log" 2>&1
desde_cero ensayo-2
casos "ensayo 2, BD nueva" campo-nuevo.js -e CAMPO=contactEmail
export KC_IMAGE=${IMAGEN_QS6:-team-f/keycloak:qs-6}-ensayo-1
desde_cero ensayo-1
casos "ensayo 1, regla del nombre" limites-nombre.js

for ensayo in ensayo-1 ensayo-2-26.8.4; do
  parche=experiments/qs-6/$ensayo/cambio.patch
  produccion=$(sed -nE 's#^\+\+\+ b/([^\t]*).*#\1#p' "$parche" | grep /src/main/)
  echo "$ensayo: $(wc -l <<< "$produccion") archivos de producción en $(awk -F/src/main/ '{print $1}' <<< "$produccion" | sort -u | wc -l) módulos; $(grep -c '^+[^+]' "$parche") líneas agregadas"
done | tee -a "$OUT/resumen.txt"
bajar > "$OUT/retiro.log" 2>&1
echo "Resultados: $OUT"
! grep -q INCONCLUSO "$OUT/resumen.txt" || exit 3
