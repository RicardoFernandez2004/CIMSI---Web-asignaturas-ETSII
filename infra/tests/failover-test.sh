#!/usr/bin/env bash
# ==============================================================================
# Proyecto CIMSI - Simulacro de caída del Feedback Service (M11)
# Responsable: Persona 5 (Pareja 3 - Automatización y Escalado)
# ==============================================================================
# Detiene temporalmente el contenedor feedback-service de la MV2, lanza
# peticiones al gateway y comprueba que Nginx redirige el tráfico a la MV4 sin
# devolver 502/504. Al terminar (o si el script falla) vuelve a arrancar el
# contenedor de la MV2.
#
# Requiere acceso SSH desde el Nodo 1 a la MV2 con la clave de despliegue.
#
# Uso:
#   ./infra/tests/failover-test.sh --yes
#   REQUESTS=200 GATEWAY_URL=http://192.168.120.54 ./infra/tests/failover-test.sh --yes
#
# Variables:
#   GATEWAY_URL  URL del gateway (por defecto http://192.168.120.54)
#   ENDPOINT     Ruta a probar (por defecto /api/feedback/reviews)
#   MV2_HOST     IP de la MV2 (por defecto 192.168.120.58)
#   SSH_USER     Usuario SSH (por defecto cimsi)
#   SSH_KEY      Clave privada (por defecto /etc/cimsi/deploy_key)
#   CONTAINER    Contenedor a detener (por defecto feedback-service)
#   REQUESTS     Número de peticiones durante la caída (por defecto 100)
#   INTERVAL     Segundos entre peticiones (por defecto 0.2)
#   AUTH_TOKEN   Token JWT opcional
# ==============================================================================

set -euo pipefail

GATEWAY_URL="${GATEWAY_URL:-http://192.168.120.54}"
ENDPOINT="${ENDPOINT:-/api/feedback/reviews}"
MV2_HOST="${MV2_HOST:-192.168.120.58}"
SSH_USER="${SSH_USER:-cimsi}"
SSH_KEY="${SSH_KEY:-/etc/cimsi/deploy_key}"
CONTAINER="${CONTAINER:-feedback-service}"
REQUESTS="${REQUESTS:-100}"
INTERVAL="${INTERVAL:-0.2}"
AUTH_TOKEN="${AUTH_TOKEN:-}"

if [ "${1:-}" != "--yes" ]; then
    cat << EOF
Este script va a detener temporalmente el contenedor '${CONTAINER}' de la MV2
(${MV2_HOST}), lanzará ${REQUESTS} peticiones a ${GATEWAY_URL}${ENDPOINT} y
volverá a arrancarlo al terminar.

Si estás seguro, ejecuta:
  $0 --yes
EOF
    exit 0
fi

for cmd in ssh curl; do
    if ! command -v "${cmd}" &> /dev/null; then
        echo "ERROR: ${cmd} no está instalado." >&2
        exit 1
    fi
done

if [ ! -f "${SSH_KEY}" ]; then
    echo "ERROR: no existe la clave SSH ${SSH_KEY}." >&2
    exit 1
fi

SSH_OPTS=(-i "${SSH_KEY}" -o BatchMode=yes -o StrictHostKeyChecking=accept-new -o ConnectTimeout=5)

remote() {
    ssh "${SSH_OPTS[@]}" "${SSH_USER}@${MV2_HOST}" "$@"
}

RESTORED=0

restart_container() {
    if [ "${RESTORED}" -eq 1 ]; then
        return 0
    fi
    echo "[INFO] Restaurando ${CONTAINER} en la MV2..."
    if remote "docker start ${CONTAINER}"; then
        RESTORED=1
    fi
}

trap restart_container EXIT
trap 'exit 130' INT TERM

echo "[INFO] Comprobando acceso SSH a ${SSH_USER}@${MV2_HOST}..."
remote "true"

echo "[INFO] Deteniendo ${CONTAINER} en la MV2..."
remote "docker stop ${CONTAINER}"

# Dejar que Nginx detecte el fallo y active el reintento hacia la MV4.
sleep 3

TMP_CODES="$(mktemp)"
trap 'restart_container; rm -f "${TMP_CODES}"' EXIT

CURL_ARGS=(-s -o /dev/null -w '%{http_code}' --max-time 10)
if [ -n "${AUTH_TOKEN}" ]; then
    CURL_ARGS+=(-H "Authorization: Bearer ${AUTH_TOKEN}")
fi

echo "[INFO] Lanzando ${REQUESTS} peticiones a ${GATEWAY_URL}${ENDPOINT}..."
for _ in $(seq 1 "${REQUESTS}"); do
    code="$(curl "${CURL_ARGS[@]}" "${GATEWAY_URL}${ENDPOINT}" || echo "000")"
    echo "${code}" >> "${TMP_CODES}"
    sleep "${INTERVAL}"
done

echo
echo "[INFO] Distribución de códigos HTTP durante la caída:"
sort "${TMP_CODES}" | uniq -c | sort -nr | sed 's/^/       /'

if grep -qE '^(502|504)$' "${TMP_CODES}"; then
    echo
    echo "[ERROR] Se han recibido errores 502/504: el balanceo no ha cubierto la caída." >&2
    exit 1
fi

echo
echo "[OK] No se han recibido 502/504. El gateway ha seguido respondiendo"
echo "     mientras el Feedback Service de la MV2 estaba detenido."

echo "[INFO] Restaurando el servicio..."
restart_container
sleep 5

FINAL_CODE="$(curl -s -o /dev/null -w '%{http_code}' --max-time 10 "${GATEWAY_URL}${ENDPOINT}" || true)"
echo "[OK] Código HTTP tras la recuperación: ${FINAL_CODE}"
echo "[INFO] Revisa en Prometheus que la sonda de la MV2 vuelve a probe_success=1."
