#!/usr/bin/env bash
# QS-4: 3 repeticiones, cada una desde un despliegue limpio.
#   bash quality/qs-4/correr.sh base                       # 1 instancia; el cambio se aplica con un "up"
#   bash quality/qs-4/correr.sh replicas [overlay-cambio]  # táctica: 2 instancias, de a una
#   bash quality/qs-4/correr.sh base qs-4-metricas deploy/overlays/qs-2-cpu4.yml   # con tácticas de otros (REQ-04)
#   PLATAFORMA=1 bash quality/qs-4/correr.sh plataforma keycloak_log_level=WARN   # KC-12: platform/deploy/deploy.ps1
# Exit: 0 si las 3 pasan · 1 si alguna falla · 3 si alguna es inconclusa.
set -uo pipefail
. "$(git rev-parse --show-toplevel)/scripts/versions.sh"   # versions.env (KC-04)
cd "$(dirname "$0")/../.." || exit 1
# shellcheck disable=SC1091 # functions of the system under test
. scripts/objetivo.sh
modo=${1:?base | replicas | plataforma}
cambio=${2:-qs-4-metricas}
shift $(( $# < 2 ? $# : 2 ))
BASE=(-f docker-compose.yml)
[[ $modo == replicas ]] && BASE+=(-f deploy/overlays/qs-4-replicas.yml)
for overlay in "$@"; do BASE+=(-f "$overlay"); done
OUT="results/qs-4/$(date +%Y%m%d-%H%M%S)-$modo-${cambio/=/-}"
final=0
# shellcheck disable=SC2034 # used by the functions of objetivo.sh
COMPOSE=("${BASE[@]}")
export DEPLOYER=ps1   # platform/: the first deployment also with deploy.ps1, same Terraform and same state
VERIFICAR=$RAIZ/verification/system/scripts
registros_info() { docker logs "$1" 2>&1 | grep -cE '"level":"INFO"| INFO  '; }
for i in 1 2 3; do
  mkdir -p "$OUT/$i"
  desplegar "$OUT/$i" || { echo "el sistema no arrancó: INCONCLUSO"; exit 3; }
  bash scripts/entorno.sh > "$OUT/$i/entorno-antes.txt"
  if [[ $modo == base ]]; then
    despliegue=(docker compose "${BASE[@]}" -f "deploy/overlays/$cambio.yml" up -d --wait)
  elif [[ $modo == plataforma ]]; then
    imagen=$(sed -n 's/^image=//p' "$OUT/$i/plataforma/environment.txt")
    # Only the two replicas may change; anything else stops the measurement before touching the system.
    bash "$VERIFICAR/deploy-verify.sh" --plan "$imagen" "$cambio" > "$OUT/$i/plan-cambio.log" 2>&1 ||
      { tail -5 "$OUT/$i/plan-cambio.log"; echo "el plan toca algo más que las réplicas: INCONCLUSO"; exit 3; }
    tail -1 "$OUT/$i/plan-cambio.log"
    despliegue=(bash "$VERIFICAR/deploy-verify.sh" "$imagen" "$cambio")
    # A replaced container takes its log with it: follow them, with the Docker events, while the change is deployed.
    seguidores=()
    for n in 1 2; do
      docker logs -ft "$PREFIJO-keycloak-$n" > "$OUT/$i/keycloak-$n-vieja.log" 2>&1 & seguidores+=($!)
      echo "keycloak-$n antes: $(registros_info "$PREFIJO-keycloak-$n") registros INFO" >> "$OUT/$i/cambio-activo.txt"
    done
    docker events --filter "container=$PREFIJO-keycloak-1" --filter "container=$PREFIJO-keycloak-2" --filter "container=$PREFIJO-lb" \
      --format '{{.TimeNano}} {{.Actor.Attributes.name}} {{.Action}}' > "$OUT/$i/docker-events.log" & seguidores+=($!)
    { date -u +'reloj de la máquina: %FT%T.%NZ'; docker info --format 'reloj de Docker: {{.SystemTime}}'; date -u +'reloj de la máquina: %FT%T.%NZ'; } > "$OUT/$i/relojes.txt"
  else
    despliegue=(bash quality/qs-4/desplegar-progresivo.sh "deploy/overlays/$cambio.yml" "$@")
  fi
  echo "== $modo, repetición $i: ${despliegue[*]}"
  python quality/qs-4/observador.py "$OUT/$i" -- "${despliegue[@]}"; rc=$?
  bash scripts/entorno.sh > "$OUT/$i/entorno-despues.txt"
  lb_log > "$OUT/$i/lb.log" 2>&1
  if [[ $modo == plataforma ]]; then
    kill "${seguidores[@]}" 2>/dev/null
    for n in 1 2; do docker logs -t "$PREFIJO-keycloak-$n" > "$OUT/$i/keycloak-$n-nueva.log" 2>&1; done
  fi
  # ¿quedó activo el cambio en TODAS las instancias? Se mira su efecto, no solo la variable.
  for c in $(contenedores keycloak); do
    docker inspect "$c" --format '{{.Name}}'
    echo "  /metrics: $(docker exec "$c" bash -c "exec 3<>/dev/tcp/127.0.0.1/9000; printf 'GET /metrics HTTP/1.1\r\nHost: x\r\nConnection: close\r\n\r\n' >&3; head -1 <&3" | tr -d '\r')"
    echo "  último registro: $(docker logs --tail 1 "$c" 2>&1 | cut -c1-60)"
    echo "  registros INFO: $(registros_info "$c")"
  done | tee -a "$OUT/$i/cambio-activo.txt"
  (( rc > final )) && final=$rc
done
grep -H 'QS-4\|logins fallidos\|ventana\|duración' "$OUT"/*/resumen.txt > "$OUT/resumen-3.txt"
bajar > "$OUT/retiro.log" 2>&1 || { cat "$OUT/retiro.log"; final=3; }
echo "Resultados: $OUT (exit $final)"; exit $final
