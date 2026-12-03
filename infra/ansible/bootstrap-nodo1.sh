#!/usr/bin/env bash
# ==============================================================================
# Bootstrap del Nodo 1 - Proyecto CIMSI
# Instala Ansible en un entorno virtual, clona el repositorio, genera los
# secretos cifrados con Ansible Vault y ejecuta site.yml.
# Debe ejecutarse como root (cloud-init ya lo hace así).
# ==============================================================================
set -euo pipefail

REPO_DIR="${REPO_DIR:-/opt/cimsi}"
REPO_URL="${REPO_URL:-https://github.com/RicardoFernandez2004/CIMSI---Web-asignaturas-ETSII.git}"
REPO_BRANCH="${REPO_BRANCH:-main}"
DEPLOY_USER="${DEPLOY_USER:-cimsi}"
DEPLOY_KEY="/etc/cimsi/deploy_key"
SECRETS_FILE="/etc/cimsi/secrets.yml"
VAULT_PASS_FILE="/etc/cimsi/vault-pass"
ANSIBLE_VENV="${ANSIBLE_VENV:-/opt/cimsi-ansible}"
LOG_FILE="/var/log/cimsi-bootstrap.log"

PEERS=(
  192.168.120.58
  192.168.120.62
  192.168.120.66
  192.168.120.70
)

mkdir -p /etc/cimsi /var/log
exec > >(tee -a "${LOG_FILE}") 2>&1

log() { echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*"; }

if [ "$(id -u)" -ne 0 ]; then
  echo "Este script debe ejecutarse como root (sudo)." >&2
  exit 1
fi

# ------------------------------------------------------------------------------
# 1. Ansible en un entorno virtual (versión moderna y reproducible)
# ------------------------------------------------------------------------------
if [ ! -x "${ANSIBLE_VENV}/bin/ansible-playbook" ]; then
  log "Instalando Ansible en ${ANSIBLE_VENV}..."
  apt-get update
  apt-get install -y python3-venv python3-pip git rsync openssl curl
  python3 -m venv "${ANSIBLE_VENV}"
  "${ANSIBLE_VENV}/bin/pip" install --upgrade pip
  "${ANSIBLE_VENV}/bin/pip" install "ansible-core>=2.17,<2.19"
fi

ANSIBLE_PLAYBOOK="${ANSIBLE_VENV}/bin/ansible-playbook"
ANSIBLE_GALAXY="${ANSIBLE_VENV}/bin/ansible-galaxy"
ANSIBLE_VAULT="${ANSIBLE_VENV}/bin/ansible-vault"

# ------------------------------------------------------------------------------
# 2. Clave SSH de despliegue
# ------------------------------------------------------------------------------
if grep -q '<CLAVE_PRIVADA_DEPLOY_ED25519>' "${DEPLOY_KEY}" 2>/dev/null; then
  log "ERROR: ${DEPLOY_KEY} todavía contiene el marcador de la clave privada."
  log "Sustituye la clave en el cloud-init del Nodo 1 y vuelve a arrancar."
  exit 1
fi

chmod 600 "${DEPLOY_KEY}"

# ------------------------------------------------------------------------------
# 3. Repositorio
# ------------------------------------------------------------------------------
if [ ! -d "${REPO_DIR}/.git" ]; then
  log "Clonando ${REPO_URL} (${REPO_BRANCH}) en ${REPO_DIR}..."
  git clone --branch "${REPO_BRANCH}" "${REPO_URL}" "${REPO_DIR}"
else
  log "Actualizando el repositorio en ${REPO_DIR}..."
  git -C "${REPO_DIR}" fetch origin "${REPO_BRANCH}"
  git -C "${REPO_DIR}" checkout "${REPO_BRANCH}"
  git -C "${REPO_DIR}" pull --ff-only origin "${REPO_BRANCH}"
fi

# ------------------------------------------------------------------------------
# 4. Secretos cifrados con Ansible Vault
# ------------------------------------------------------------------------------
if [ ! -s "${VAULT_PASS_FILE}" ]; then
  log "Generando la contraseña de Ansible Vault..."
  umask 077
  openssl rand -base64 32 > "${VAULT_PASS_FILE}"
fi
chmod 600 "${VAULT_PASS_FILE}"

encrypt_secrets() {
  local input="$1"
  local output
  output="$(mktemp)"
  "${ANSIBLE_VAULT}" encrypt \
    --vault-password-file "${VAULT_PASS_FILE}" \
    --output "${output}" \
    "${input}"
  mv "${output}" "${SECRETS_FILE}"
  chmod 600 "${SECRETS_FILE}"
}

if [ ! -s "${SECRETS_FILE}" ]; then
  log "Generando secretos en ${SECRETS_FILE}..."
  tmp_secrets="$(mktemp)"
  cat > "${tmp_secrets}" <<EOF
secret_key: "$(openssl rand -hex 32)"
postgres_password: "$(openssl rand -hex 24)"
EOF
  encrypt_secrets "${tmp_secrets}"
  rm -f "${tmp_secrets}"
elif ! head -n 1 "${SECRETS_FILE}" | grep -q '^[$]ANSIBLE_VAULT'; then
  log "Cifrando ${SECRETS_FILE}, que estaba en texto plano..."
  tmp_secrets="$(mktemp)"
  cp "${SECRETS_FILE}" "${tmp_secrets}"
  encrypt_secrets "${tmp_secrets}"
  rm -f "${tmp_secrets}"
fi

# ------------------------------------------------------------------------------
# 5. Colecciones de Ansible
# ------------------------------------------------------------------------------
log "Instalando colecciones de Ansible..."
"${ANSIBLE_GALAXY}" collection install -r "${REPO_DIR}/infra/ansible/requirements.yml"

# ------------------------------------------------------------------------------
# 6. Esperar a los nodos 2-5
# ------------------------------------------------------------------------------
wait_for_peer() {
  local host="$1"
  local attempt
  for attempt in $(seq 1 90); do
    if timeout 2 bash -c "</dev/tcp/${host}/22" 2>/dev/null; then
      return 0
    fi
    sleep 5
  done
  log "ERROR: no se pudo alcanzar ${host}:22"
  return 1
}

wait_for_ssh() {
  local host="$1"
  local attempt
  for attempt in $(seq 1 60); do
    if ssh -i "${DEPLOY_KEY}" \
      -o BatchMode=yes \
      -o StrictHostKeyChecking=accept-new \
      -o ConnectTimeout=5 \
      "${DEPLOY_USER}@${host}" true 2>/dev/null; then
      return 0
    fi
    sleep 5
  done
  log "ERROR: no se pudo autenticar por SSH en ${DEPLOY_USER}@${host}"
  return 1
}

for peer in "${PEERS[@]}"; do
  log "Esperando a ${peer}:22..."
  wait_for_peer "${peer}"
done

for peer in "${PEERS[@]}"; do
  log "Comprobando SSH en ${DEPLOY_USER}@${peer}..."
  wait_for_ssh "${peer}"
done

# ------------------------------------------------------------------------------
# 7. Playbook
# ------------------------------------------------------------------------------
cd "${REPO_DIR}"

for attempt in 1 2 3; do
  log "Ejecutando el playbook (intento ${attempt}/3)..."
  if "${ANSIBLE_PLAYBOOK}" \
    -i "${REPO_DIR}/infra/ansible/inventory.ini" \
    "${REPO_DIR}/infra/ansible/site.yml" \
    -e "@${SECRETS_FILE}" \
    --vault-password-file "${VAULT_PASS_FILE}"; then
    log "Despliegue completado correctamente."
    exit 0
  fi
  log "El playbook ha fallado. Reintentando en 30 segundos..."
  sleep 30
done

log "ERROR: el despliegue no ha terminado correctamente tras 3 intentos."
exit 1
