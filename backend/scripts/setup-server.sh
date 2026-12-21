#!/usr/bin/env bash
set -euo pipefail

# Aegis Platform — Server Installation, Key Generation & 30-Day Credentials Summary
# Usage: ./backend/scripts/setup-server.sh [profile]
# Profiles: core (default), cybersecurity, network, productivity, collaboration, ai, complete

PROFILE="${1:-core}"
BACKEND_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ENV_FILE="${BACKEND_DIR}/.env"
TEMPLATE_FILE="${BACKEND_DIR}/configuration/.env.example"
CERTS_DIR="${BACKEND_DIR}/configuration/certs"
CRED_FILE="${BACKEND_DIR}/AEGIS_CREDENTIALS_30DAYS.txt"

echo "=== [1/5] Checking & Installing Docker and Docker Compose ==="
install_docker_linux() {
  if command -v apt-get >/dev/null 2>&1; then
    sudo apt-get update -y
    sudo apt-get install -y ca-certificates curl gnupg openssl
    if ! command -v docker >/dev/null 2>&1; then
      curl -fsSL https://get.docker.com | sudo sh
    fi
    if ! docker compose version >/dev/null 2>&1; then
      sudo apt-get install -y docker-compose-plugin || true
    fi
  elif command -v dnf >/dev/null 2>&1; then
    sudo dnf install -y dnf-plugins-core curl openssl
    if ! command -v docker >/dev/null 2>&1; then
      curl -fsSL https://get.docker.com | sudo sh
    fi
    if ! docker compose version >/dev/null 2>&1; then
      sudo dnf install -y docker-compose-plugin || true
    fi
  else
    echo "ERROR: Unsupported package manager. Install Docker and Docker Compose v2 manually."
    exit 1
  fi
  sudo systemctl enable --now docker || true
}

if ! command -v docker >/dev/null 2>&1 || ! docker compose version >/dev/null 2>&1; then
  if [[ "$(uname -s)" == "Linux" ]]; then
    install_docker_linux
  elif [[ "$(uname -s)" == "Darwin" ]]; then
    echo "Install Docker Desktop for macOS (includes Docker Compose v2): https://www.docker.com/products/docker-desktop/"
    exit 1
  else
    echo "ERROR: Docker & Docker Compose v2 are required."
    exit 1
  fi
fi
echo "[OK] Docker & Docker Compose available: $(docker compose version)"

echo ""
echo "=== [2/5] Generating Keys, Secrets & TLS Certificate ==="
mkdir -p "${BACKEND_DIR}/data" "${BACKEND_DIR}/backups" "${CERTS_DIR}"

if [[ ! -f "${ENV_FILE}" ]]; then
  cp "${TEMPLATE_FILE}" "${ENV_FILE}"
fi
chmod 600 "${ENV_FILE}"

python3 - <<PYEOF
import secrets, pathlib

env_path = pathlib.Path("${ENV_FILE}")
text = env_path.read_text()
placeholders = {
    "replace-with-strong-random-pairing-token": secrets.token_urlsafe(24),
    "replace-with-strong-db-password": secrets.token_urlsafe(24),
    "replace-with-64-char-random-secret": secrets.token_hex(32),
    "replace-with-argon2-admin-token": secrets.token_urlsafe(24),
}
for old, val in placeholders.items():
    if old in text:
        text = text.replace(old, val)
env_path.write_text(text)
PYEOF

if [[ ! -f "${CERTS_DIR}/aegis-gateway.crt" || ! -f "${CERTS_DIR}/aegis-gateway.key" ]]; then
  if command -v openssl >/dev/null 2>&1; then
    openssl req -x509 -newkey rsa:4096 -sha256 -days 3650 -nodes \
      -keyout "${CERTS_DIR}/aegis-gateway.key" \
      -out "${CERTS_DIR}/aegis-gateway.crt" \
      -subj "/CN=aegis-gateway.local/O=Aegis SecOps" >/dev/null 2>&1
    chmod 600 "${CERTS_DIR}/aegis-gateway.key"
    echo "[OK] Generated self-signed TLS keypair in ${CERTS_DIR}"
  fi
fi

echo ""
echo "=== [3/5] Starting Docker Compose (profile: ${PROFILE}) ==="
docker compose -f "${BACKEND_DIR}/docker-compose.yml" --env-file "${ENV_FILE}" --profile "${PROFILE}" up -d

echo ""
echo "=== [4/5] Writing 30-Day Temporary Credentials & Connection File ==="
SERVER_IPS="$(hostname -I 2>/dev/null | xargs || ipconfig getifaddr en0 2>/dev/null || echo '127.0.0.1')"
PRIMARY_IP="$(echo "${SERVER_IPS}" | awk '{print $1}')"
EXPIRY_DATE="$(date -u -d '+30 days' '+%Y-%m-%d %H:%M:%S UTC' 2>/dev/null || date -u -v+30d '+%Y-%m-%d %H:%M:%S UTC' 2>/dev/null || echo '30 days from creation')"

set -a
# shellcheck disable=SC1090
source "${ENV_FILE}"
set +a

cat > "${CRED_FILE}" <<EOF
================================================================================
  AEGIS UNIFIED PLATFORM — SERVER CREDENTIALS & CONNECTION SUMMARY
================================================================================
  WARNING: This temporary file will be AUTOMATICALLY DELETED in 30 DAYS
           (after ${EXPIRY_DATE}) if not saved/moved elsewhere!
           Save these values into your Aegis Password Vault or KeePass.

  Server IP Address(es) : ${SERVER_IPS}
  Active Compose Profile: ${PROFILE}
  Gateway URL           : http://${PRIMARY_IP}:${AEGIS_GATEWAY_PORT:-8443}
  Health Endpoint       : http://${PRIMARY_IP}:${AEGIS_GATEWAY_PORT:-8443}/health

--------------------------------------------------------------------------------
  GENERATED KEYS & LOGIN CREDENTIALS
--------------------------------------------------------------------------------
  Mobile Pairing Token (AEGIS_PAIRING_TOKEN) : ${AEGIS_PAIRING_TOKEN}
  PostgreSQL Database                        : ${POSTGRES_DB:-aegis}
  PostgreSQL Username                        : ${POSTGRES_USER:-aegis}
  PostgreSQL Password                        : ${POSTGRES_PASSWORD}
  Authentik Secret Key                       : ${AUTHENTIK_SECRET_KEY}
  Vaultwarden Admin Token                    : ${VAULTWARDEN_ADMIN_TOKEN}
  TLS Certificate Path                       : ${CERTS_DIR}/aegis-gateway.crt
  TLS Private Key Path                       : ${CERTS_DIR}/aegis-gateway.key

--------------------------------------------------------------------------------
  SERVICE PORTS & INTERNAL ENDPOINTS (docker-compose.yml)
--------------------------------------------------------------------------------
  [core]
    - aegis-gateway    : ${PRIMARY_IP}:${AEGIS_GATEWAY_PORT:-8443} -> container :8000
    - aegis-postgres   : internal (aegis_core_net:5432)
    - vaultwarden      : internal (aegis_core_net:80)
    - twofauth         : internal (aegis_core_net:8000)
    - authentik-server : internal (aegis_core_net:9000)
  [cybersecurity]
    - mobsf            : internal (aegis_sec_net:8000)
    - trivy-server     : internal (aegis_sec_net:4954)
  [network]
    - suricata         : host network (interface: ${AEGIS_CAPTURE_INTERFACE:-eth0})
    - pihole           : internal (aegis_core_net:80/53)
    - headscale        : internal (aegis_core_net:8080)
  [productivity / collaboration]
    - openproject      : internal (aegis_core_net:8080)
    - nextcloud        : internal (aegis_core_net:80)
    - mattermost       : internal (aegis_core_net:8065)
  [ai]
    - ollama           : internal (aegis_ai_net:11434)
    - qdrant           : internal (aegis_ai_net:6333)
================================================================================
EOF

chmod 600 "${CRED_FILE}"
echo "[OK] Credentials written to: ${CRED_FILE}"

echo ""
echo "=== [5/5] Scheduling 30-Day Auto-Deletion ==="
CLEANUP_CMD="rm -f '${CRED_FILE}'"
if command -v at >/dev/null 2>&1; then
  echo "${CLEANUP_CMD}" | at now + 30 days 2>/dev/null || true
  echo "[OK] Scheduled deletion via 'at' in 30 days."
fi

if command -v crontab >/dev/null 2>&1; then
  CRON_JOB="0 3 * * * find '${BACKEND_DIR}' -maxdepth 1 -name 'AEGIS_CREDENTIALS_30DAYS.txt' -mtime +30 -delete"
  (crontab -l 2>/dev/null | grep -v 'AEGIS_CREDENTIALS_30DAYS.txt'; echo "${CRON_JOB}") | crontab - 2>/dev/null || true
  echo "[OK] Registered daily cron check to delete ${CRED_FILE} after 30 days."
fi

echo ""
echo "Setup complete! View your temporary credentials (expires in 30 days):"
echo "  cat '${CRED_FILE}'"
