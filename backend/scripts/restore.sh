#!/usr/bin/env bash
set -euo pipefail
BACKUP_DIR="${1:?Usage: restore.sh <backup-dir>}"
if [[ ! -d "${BACKUP_DIR}" ]]; then
  echo "Backup directory not found: ${BACKUP_DIR}"
  exit 1
fi
read -r -p "Restore will overwrite current PostgreSQL and Vaultwarden volumes. Type RESTORE to confirm: " confirm
[[ "${confirm}" == "RESTORE" ]] || { echo "Aborted."; exit 1; }
docker run --rm -v aegis_pg_data:/data -v "${BACKUP_DIR}:/backup:ro" alpine sh -c "rm -rf /data/* && tar xzf /backup/pg_data.tar.gz -C /data"
docker run --rm -v vaultwarden_data:/data -v "${BACKUP_DIR}:/backup:ro" alpine sh -c "rm -rf /data/* && tar xzf /backup/vaultwarden.tar.gz -C /data"
echo "[Aegis] Restore complete."
