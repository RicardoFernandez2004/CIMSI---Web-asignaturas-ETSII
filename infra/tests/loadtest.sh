#!/usr/bin/env bash
# ==============================================================================
# Proyecto CIMSI - Prueba de carga del API Gateway (M11)
# Responsable: Persona 5 (Pareja 3 - Automatización y Escalado)
# ==============================================================================
# Lanza Apache Bench contra el gateway Nginx para medir disponibilidad y
# rendimiento del servicio Feedback. Los resultados se guardan en un fichero
# para poder adjuntarlos como evidencia en la memoria.
#
# Uso:
#   ./infra/tests/loadtest.sh
#   BASE_URL=http://192.168.120.54 REQUESTS=2000 CONCURRENCY=100 \
#       ./infra/tests/loadtest.sh
#   AUTH_TOKEN="<jwt>" ./infra/tests/loadtest.sh
#
# Variables:
#   BASE_URL     URL del gateway (por defecto http://192.168.120.54)
#   ENDPOINT     Ruta a probar (por defecto /api/feedback/reviews)
#   REQUESTS     Número total de peticiones (por defecto 1000)
#   CONCURRENCY  Peticiones concurrentes (por defecto 50)
#   TIMEOUT      Timeout por petición en segundos (por defecto 10)
#   AUTH_TOKEN   Token JWT opcional para probar con sesión autenticada
#   OUT_DIR      Directorio de resultados (por defecto ./resultados)
# ==============================================================================

set -euo pipefail

BASE_URL="${BASE_URL:-http://192.168.120.54}"
ENDPOINT="${ENDPOINT:-/api/feedback/reviews}"
REQUESTS="${REQUESTS:-1000}"
CONCURRENCY="${CONCURRENCY:-50}"
TIMEOUT="${TIMEOUT:-10}"
AUTH_TOKEN="${AUTH_TOKEN:-}"
OUT_DIR="${OUT_DIR:-./resultados}"

show_help() {
    cat << EOF
Uso: ./loadtest.sh [OPCIONES]

Opciones:
  -h, --help   Muestra esta ayuda.

Variables de entorno:
  BASE_URL      URL del gateway (actual: ${BASE_URL})
  ENDPOINT      Ruta a probar (actual: ${ENDPOINT})
  REQUESTS      Peticiones totales (actual: ${REQUESTS})
  CONCURRENCY   Concurrencia (actual: ${CONCURRENCY})
  TIMEOUT       Timeout por petición (actual: ${TIMEOUT}s)
  AUTH_TOKEN    Token JWT opcional
  OUT_DIR       Directorio de resultados (actual: ${OUT_DIR})

Ejemplos:
  ./loadtest.sh
  REQUESTS=2000 CONCURRENCY=100 ./loadtest.sh
  AUTH_TOKEN="\$TOKEN" ./loadtest.sh
EOF
}

if [ "${1:-}" = "-h" ] || [ "${1:-}" = "--help" ]; then
    show_help
    exit 0
fi

if ! command -v ab &> /dev/null; then
    echo "ERROR: Apache Bench (ab) no está instalado." >&2
    echo "Instálalo con: sudo apt-get install apache2-utils" >&2
    exit 1
fi

if ! command -v curl &> /dev/null; then
    echo "ERROR: curl no está instalado." >&2
    exit 1
fi

URL="${BASE_URL}${ENDPOINT}"
mkdir -p "${OUT_DIR}"
OUT_FILE="${OUT_DIR}/ab_$(date '+%Y%m%d_%H%M%S').txt"

echo "[INFO] Comprobando que el gateway responde en ${URL}..."
HTTP_CODE="$(curl -s -o /dev/null -w '%{http_code}' --max-time "${TIMEOUT}" "${URL}" || true)"
if [ "${HTTP_CODE}" = "000" ]; then
    echo "ERROR: no se puede conectar con ${URL}" >&2
    exit 1
fi
echo "[OK] El gateway responde con HTTP ${HTTP_CODE}."

AB_ARGS=(-n "${REQUESTS}" -c "${CONCURRENCY}" -s "${TIMEOUT}")
if [ -n "${AUTH_TOKEN}" ]; then
    AB_ARGS+=(-H "Authorization: Bearer ${AUTH_TOKEN}")
    echo "[INFO] Se enviará la cabecera Authorization con el token indicado."
else
    echo "[INFO] Sin token: se esperan respuestas 401 si el endpoint requiere autenticación."
fi

{
    echo "============================================================"
    echo "Prueba de carga CIMSI"
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S')"
    echo "URL: ${URL}"
    echo "Peticiones: ${REQUESTS}"
    echo "Concurrencia: ${CONCURRENCY}"
    echo "Timeout: ${TIMEOUT}s"
    echo "Autenticación: $([ -n "${AUTH_TOKEN}" ] && echo 'sí' || echo 'no')"
    echo "============================================================"
    echo
} | tee "${OUT_FILE}"

ab "${AB_ARGS[@]}" "${URL}" | tee -a "${OUT_FILE}"

echo
echo "[OK] Resultado guardado en ${OUT_FILE}"
echo "[INFO] Para la evidencia de la memoria, adjunta este fichero junto a las"
echo "       gráficas de CPU/RAM de Prometheus del apartado 8.3."
