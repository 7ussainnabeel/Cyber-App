#!/usr/bin/env bash
set -euo pipefail
BACKEND_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
echo "[Aegis] Stopping and removing containers (persistent volumes and user data are PRESERVED by default)."
docker compose -f "${BACKEND_DIR}/docker-compose.yml" --profile complete down
echo "[Aegis] Containers removed. Persistent volumes remain intact."
