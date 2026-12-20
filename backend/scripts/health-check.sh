#!/usr/bin/env bash
set -euo pipefail
BACKEND_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
echo "[Aegis] Service Health:"
docker compose -f "${BACKEND_DIR}/docker-compose.yml" ps
curl -fsS "http://localhost:${AEGIS_GATEWAY_PORT:-8443}/health" || echo "Gateway unreachable on localhost"
