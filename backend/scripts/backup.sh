#!/usr/bin/env bash
set -euo pipefail
BACKEND_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TS="$(date +%Y%m%d-%H%M%S)"
OUT="${BACKEND_DIR}/backups/aegis-backup-${TS}"
mkdir -p "${OUT}"
cp "${BACKEND_DIR}/.env" "${OUT}/.env.bak" 2>/dev/null || true
docker run --rm -v aegis_pg_data:/data:ro -v "${OUT}:/backup" alpine tar czf /backup/pg_data.tar.gz -C /data .
docker run --rm -v vaultwarden_data:/data:ro -v "${OUT}:/backup" alpine tar czf /backup/vaultwarden.tar.gz -C /data .
echo "[Aegis] Backup written to ${OUT}"
