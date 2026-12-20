#!/usr/bin/env bash
set -euo pipefail
BACKEND_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ENV_FILE="${BACKEND_DIR}/.env"
if [[ ! -f "${ENV_FILE}" ]]; then
  cp "${BACKEND_DIR}/configuration/.env.example" "${ENV_FILE}"
fi
echo "[Aegis] Generating random local secrets if placeholders remain..."
python3 - <<PYEOF
import secrets, pathlib
p = pathlib.Path("${ENV_FILE}")
text = p.read_text()
replacements = {
    "replace-with-strong-random-pairing-token": secrets.token_urlsafe(24),
    "replace-with-strong-db-password": secrets.token_urlsafe(24),
    "replace-with-64-char-random-secret": secrets.token_hex(32),
    "replace-with-argon2-admin-token": secrets.token_urlsafe(24),
}
for k, v in replacements.items():
    if k in text:
        text = text.replace(k, v)
p.write_text(text)
print("[Aegis] Configuration updated at", p)
PYEOF
