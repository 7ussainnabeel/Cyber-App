#!/usr/bin/env bash
set -euo pipefail
BACKEND_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROFILE="${1:-complete}"
echo "[Aegis] Stopping profile: ${PROFILE} (persistent volumes preserved)"
docker compose -f "${BACKEND_DIR}/docker-compose.yml" --env-file "${BACKEND_DIR}/.env" --profile "${PROFILE}" stop
