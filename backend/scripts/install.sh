#!/usr/bin/env bash
set -euo pipefail
BACKEND_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
echo "[Aegis] Checking Docker & Compose prerequisites..."
command -v docker >/dev/null 2>&1 || { echo "Docker is required."; exit 1; }
docker compose version >/dev/null 2>&1 || { echo "Docker Compose v2 plugin is required."; exit 1; }
mkdir -p "${BACKEND_DIR}/data" "${BACKEND_DIR}/backups"
if [[ ! -f "${BACKEND_DIR}/.env" ]]; then
  cp "${BACKEND_DIR}/configuration/.env.example" "${BACKEND_DIR}/.env"
  echo "[Aegis] Created ${BACKEND_DIR}/.env from template. Run ./scripts/configure.sh before starting."
fi
echo "[Aegis] Install check complete."
