#!/usr/bin/env bash
# Construye la imagen de un ensayo de QS-6 a partir de su parche, sin tocar las fuentes descargadas:
#   bash experiments/qs-6/construir.sh ensayo-1     ->  team-f/keycloak:qs-6-ensayo-1
#   KC_IMAGE=team-f/keycloak:qs-6-ensayo-1 docker compose up -d --wait
set -euo pipefail
cd "$(dirname "$0")"
. "$(git rev-parse --show-toplevel)/scripts/versions.sh"   # versions.env (KC-04)
ensayo=${1:?uso: construir.sh <carpeta del ensayo>}
parche="$PWD/$ensayo/cambio.patch"
ctx=$(mktemp -d); trap 'rm -rf "$ctx"' EXIT
mkdir "$ctx/fuentes"
# Copia solo los archivos que el parche modifica (los nuevos los crea el propio parche)
# shellcheck disable=SC2013 # paths in the patch have no spaces
for f in $(sed -nE 's#^--- a/([^\t]*).*#\1#p' "$parche"); do
  mkdir -p "$ctx/fuentes/$(dirname "$f")"; cp "${KEYCLOAK_SRC:-../../../../.keycloak/src}/$f" "$ctx/fuentes/$f"
done
(cd "$ctx/fuentes" && git init -q . && git apply --ignore-whitespace "$parche" && rm -rf .git)
cp Dockerfile empaquetar.sh "$ctx/"
docker build -t "team-f/keycloak:qs-6-$ensayo" --build-arg BASE="${KC_IMAGE:-$KEYCLOAK_LEGACY_IMAGE}" --build-arg KEYCLOAK_LEGACY_VERSION="$KEYCLOAK_LEGACY_VERSION" "$(cygpath -m "$ctx" 2>/dev/null || echo "$ctx")"
