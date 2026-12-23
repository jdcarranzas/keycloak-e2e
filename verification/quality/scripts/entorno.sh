#!/usr/bin/env bash
# Describe el entorno de una corrida (PDF §3.3). Lee lo que REALMENTE está corriendo, no lo configurado.
#   bash scripts/entorno.sh > results/qs-N/<fecha>/entorno.txt
set -euo pipefail
. "$(git rev-parse --show-toplevel)/scripts/versions.sh"   # versions.env (KC-04)
cd "$(dirname "$0")/.."

# shellcheck disable=SC1091 # functions of the system under test
. scripts/objetivo.sh
ids=$(contenedores)
[[ -n "$ids" ]] || { echo "El sistema no está desplegado: docker compose up -d --wait" >&2; exit 3; }

echo "fecha=$(date -Is)"
echo "commit=$(git rev-parse HEAD)"
echo "cambios_sin_commit=$(git status --porcelain -- . ':!results' | wc -l)"
echo "so=$(uname -sr)"
docker info --format 'docker={{.ServerVersion}} cpus={{.NCPU}} memoria_bytes={{.MemTotal}} ({{.OperatingSystem}})'
echo "--- overlays activos, por contenedor"
for id in $ids; do
  IFS=, read -ra archivos <<< "$(docker inspect "$id" --format '{{with index .Config.Labels "com.docker.compose.project.config_files"}}{{.}}{{end}}')"
  echo "$(docker inspect "$id" --format '{{.Name}}') $(printf '%s ' "${archivos[@]##*[\\/]}")"
done
echo "--- contenedores: imagen, id, límites"
# shellcheck disable=SC2086 # several container ids; splitting is intended
docker inspect $ids --format '{{.Name}} {{.Config.Image}} {{.Image}} nanocpus={{.HostConfig.NanoCpus}} memoria={{.HostConfig.Memory}}'
echo "--- comando de Keycloak"
# shellcheck disable=SC2046 # several container ids; splitting is intended
docker inspect $(contenedores keycloak) --format '{{.Name}} {{json .Config.Cmd}}'
echo "--- otros contenedores encendidos en la máquina (compiten por CPU)"
docker ps --format '{{.Names}}' | grep -v "^$PREFIJO-" || echo "ninguno"
