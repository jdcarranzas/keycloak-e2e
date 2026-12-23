#!/usr/bin/env bash
# KC-13a (R9): what fails for the user with the database down and with a replica starting, under one health check policy.
#   PLATAFORMA=1 TF_VAR_lb_health_path=/health/live|/health/ready bash quality/politica/correr.sh     (through scripts/medir.sh)
# There is no threshold: it counts failures to compare the two policies. Exit: 0 measured · 3 INCONCLUSO.
set -uo pipefail
cd "$(dirname "$0")/../.." || exit 1
# shellcheck disable=SC1091 # functions of the system under test
. scripts/objetivo.sh
: "${PLATAFORMA:?only for platform/}" "${TF_VAR_lb_health_path:?/health/live | /health/ready}"
export DEPLOYER=ps1
OUT="results/politica/$(date +%Y%m%d-%H%M%S)${TF_VAR_lb_health_path//\//-}"
mkdir -p "$OUT"
desplegar "$OUT" || { echo "el sistema no arrancó: INCONCLUSO"; exit 3; }
docker exec "$PREFIJO-lb" grep -n 'httpchk\|default-server' /usr/local/etc/haproxy/haproxy.cfg | tee "$OUT/chequeo.txt"
grep -q "httpchk GET $TF_VAR_lb_health_path" "$OUT/chequeo.txt" || { echo "HAProxy no usa la política pedida: INCONCLUSO"; exit 3; }
python quality/politica/cliente.py "$OUT" "$PREFIJO"; rc=$?
lb_log > "$OUT/lb.log" 2>&1
for n in 1 2; do docker logs -t "$PREFIJO-keycloak-$n" > "$OUT/keycloak-$n.log" 2>&1; done
bajar > "$OUT/retiro.log" 2>&1 || { cat "$OUT/retiro.log"; rc=3; }
echo "Resultados: $OUT (exit $rc)"; exit $rc
