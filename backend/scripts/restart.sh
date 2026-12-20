#!/usr/bin/env bash
set -euo pipefail
BACKEND_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROFILE="${1:-core}"
"${BACKEND_DIR}/scripts/stop.sh" "${PROFILE}"
"${BACKEND_DIR}/scripts/start.sh" "${PROFILE}"
