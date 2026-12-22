# shellcheck shell=bash # sourced, no shebang
# KC-12: which system the scenarios of D4 measure. Source it from verification/quality/ after versions.sh.
#   PLATAFORMA unset   the compose of D4, as project COMPOSE_PROJECT_NAME (default: team-f-delivery4), at localhost:KC_PORT
#   PLATAFORMA=1       platform/ as keycloak-verify-prod-*, deployed and destroyed by verify-system.sh up / down
# The scripts call these functions with their overlays in the array COMPOSE; neither thresholds nor assertions depend on this file.
export MSYS_NO_PATHCONV=1
if [[ -n ${PLATAFORMA:-} ]]; then
  PREFIJO=keycloak-verify-prod
  export URL_SISTEMA=http://127.0.0.1:18081
else
  export COMPOSE_PROJECT_NAME=${COMPOSE_PROJECT_NAME:-team-f-delivery4}
  PREFIJO=$COMPOSE_PROJECT_NAME
  export URL_SISTEMA=${URL_SISTEMA:-http://localhost:${KC_PORT:-28080}}
fi
export PLATAFORMA=${PLATAFORMA:-} PREFIJO
RAIZ=$(git rev-parse --show-toplevel)
ruta_host() { cygpath -m "$1" 2>/dev/null || echo "$1"; }

compose() { docker compose "${COMPOSE[@]}" "$@"; }

bajar() {
  if [[ -z $PLATAFORMA ]]; then compose down -v; return; fi
  [[ -d $RAIZ/.verify ]] || return 0
  bash "$RAIZ/verification/system/scripts/verify-system.sh" down
}

desplegar() { # desplegar <folder for the logs>: clean system, new data. REALM: the realm for platform/ (compose uses overlays)
  if [[ -z $PLATAFORMA ]]; then bajar >/dev/null 2>&1; compose up -d --wait > "$1/despliegue.log" 2>&1; return; fi
  mkdir -p "$1/plataforma"
  { bajar && VERIFY_OUT="verification/quality/$1/plataforma" REALM_JSON="verification/quality/${REALM:-deploy/realm/team-f-realm.json}" \
      bash "$RAIZ/verification/system/scripts/verify-system.sh" up; } > "$1/despliegue.log" 2>&1 || return 3
  # shellcheck disable=SC1091 # written by verify-system.sh up
  ADMIN_PASSWORD=$(. "$RAIZ/.verify/terraform/run.env" && echo "$ADMIN_PASSWORD")
  export ADMIN_PASSWORD
}

contenedores() { # ids of a service (keycloak, kc-db, lb) or, without arguments, of the whole system
  if [[ -z $PLATAFORMA ]]; then docker compose ps -q "$@"; return; fi
  local nombre=${1:-}
  case $nombre in kc-db) nombre=postgres ;; esac
  docker ps -q --filter "name=^$PREFIJO-$nombre"
}

k6() { # k6 [-e NAME=value ...] run <script>, inside the network of the system and against its load balancer
  if [[ -z $PLATAFORMA ]]; then compose run --rm -T --name "$PREFIJO-k6" "$@"; return; fi
  local antes=()
  while [[ $1 == -e ]]; do antes+=(-e "$2"); shift 2; done
  [[ $1 == k6 ]] && shift
  docker run --rm --name "$PREFIJO-k6" --network "$PREFIJO-backend" --user root -e BASE_URL=http://keycloak-lb:8080 -e ADMIN_PASSWORD \
    ${FUERZA_BRUTA:+-e FUERZA_BRUTA="$FUERZA_BRUTA"} "${antes[@]}" \
    -v "$(ruta_host "$PWD/quality"):/quality:ro" -v "$(ruta_host "$PWD/results"):/results" -w /quality "$K6_IMAGE@$K6_DIGEST" "$@"
}

lb_log() { if [[ -z $PLATAFORMA ]]; then compose logs lb --no-log-prefix --timestamps; else docker logs -t "$PREFIJO-lb"; fi; }
