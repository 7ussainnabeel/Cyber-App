#!/usr/bin/env bash
set -euo pipefail
BACKEND_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SERVICE="${1:-}"
if [[ -n "${SERVICE}" ]]; then
  docker compose -f "${BACKEND_DIR}/docker-compose.yml" logs -f --tail=200 "${SERVICE}"
else
  docker compose -f "${BACKEND_DIR}/docker-compose.yml" logs -f --tail=100
fi
