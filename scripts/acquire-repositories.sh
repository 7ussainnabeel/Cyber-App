#!/usr/bin/env bash
set -euo pipefail

# Phase 1: Clone and acquire all upstream repositories into repositories/upstream/
# Preserves original source, records commit hashes, tags, and licenses.
# Never deletes existing repositories.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
UPSTREAM_DIR="${ROOT_DIR}/repositories/upstream"
MANIFEST_OUT="${ROOT_DIR}/deployment/manifests/acquired-repos.tsv"
LICENSES_DIR="${ROOT_DIR}/licenses"

mkdir -p "$UPSTREAM_DIR" "$(dirname "$MANIFEST_OUT")" "$LICENSES_DIR"

if [[ ! -f "$MANIFEST_OUT" ]]; then
  printf 'id\turl\tcommit\tdescribe\tlicense_file\tacquired_at\n' > "$MANIFEST_OUT"
fi

REPOS=(
  "wazuh|https://github.com/wazuh/wazuh.git"
  "suricata|https://github.com/OISF/suricata.git"
  "zeek|https://github.com/zeek/zeek.git"
  "nmap|https://github.com/nmap/nmap.git"
  "greenbone|https://github.com/greenbone/gvmd.git"
  "zap|https://github.com/zaproxy/zaproxy.git"
  "nuclei|https://github.com/projectdiscovery/nuclei.git"
  "trivy|https://github.com/aquasecurity/trivy.git"
  "gitleaks|https://github.com/gitleaks/gitleaks.git"
  "velociraptor|https://github.com/Velocidex/velociraptor.git"
  "thehive|https://github.com/TheHive-Project/TheHive.git"
  "timesketch|https://github.com/google/timesketch.git"
  "mobsf|https://github.com/MobSF/Mobile-Security-Framework-MobSF.git"
  "vaultwarden|https://github.com/dani-garcia/vaultwarden.git"
  "bitwarden-server|https://github.com/bitwarden/server.git"
  "passbolt|https://github.com/Passbolt/passbolt_api.git"
  "keepassxc|https://github.com/keepassxreboot/keepassxc.git"
  "2fauth|https://github.com/Bubka/2FAuth.git"
  "openproject|https://github.com/opf/openproject.git"
  "vikunja|https://github.com/go-vikunja/vikunja.git"
  "taiga|https://github.com/taigaio/taiga-back.git"
  "leantime|https://github.com/Leantime/leantime.git"
  "plane|https://github.com/makeplane/plane.git"
  "kanboard|https://github.com/kanboard/kanboard.git"
  "wekan|https://github.com/wekan/wekan.git"
  "redmine|https://github.com/redmine/redmine.git"
  "worklenz|https://github.com/Worklenz/worklenz.git"
  "bitchat|https://github.com/permissionlesstech/bitchat.git"
  "bitchat-android|https://github.com/permissionlesstech/bitchat-android.git"
  "mattermost|https://github.com/mattermost/mattermost.git"
  "zulip|https://github.com/zulip/zulip.git"
  "synapse|https://github.com/element-hq/synapse.git"
  "element-android|https://github.com/element-hq/element-android.git"
  "element-x-ios|https://github.com/element-hq/element-x-ios.git"
  "nextcloud-spreed|https://github.com/nextcloud/spreed.git"
  "rocketchat|https://github.com/RocketChat/Rocket.Chat.git"
  "project-nomad|https://github.com/Crosstalk-Solutions/project-nomad.git"
  "snipe-it|https://github.com/snipe/snipe-it.git"
  "glpi|https://github.com/glpi-project/glpi.git"
  "zammad|https://github.com/zammad/zammad.git"
  "freescout|https://github.com/freescout-helpdesk/freescout.git"
  "orangehrm|https://github.com/orangehrm/orangehrm.git"
  "frappe-hrms|https://github.com/frappe/hrms.git"
  "bookstack|https://github.com/BookStackApp/BookStack.git"
  "wikijs|https://github.com/requarks/wiki.git"
  "docmost|https://github.com/docmost/docmost.git"
  "nextcloud|https://github.com/nextcloud/server.git"
  "appflowy|https://github.com/AppFlowy-IO/AppFlowy.git"
  "affine|https://github.com/toeverything/AFFiNE.git"
  "cryptomator|https://github.com/cryptomator/cryptomator.git"
  "veracrypt|https://github.com/veracrypt/VeraCrypt.git"
  "age|https://github.com/FiloSottile/age.git"
  "openssl|https://github.com/openssl/openssl.git"
  "pi-hole|https://github.com/pi-hole/pi-hole.git"
  "headscale|https://github.com/juanfont/headscale.git"
  "ollama|https://github.com/ollama/ollama.git"
  "qdrant|https://github.com/qdrant/qdrant.git"
  "rackline|https://github.com/7assanyahya/rackline.git"
  "it-tools|https://github.com/CorentinTh/it-tools.git"
  "appwrite|https://github.com/appwrite/appwrite.git"
  "drawio-desktop|https://github.com/jgraph/drawio-desktop.git"
  "dolphy|https://github.com/unvoiddd/Dolphy-App.git"
)

FILTER="${1:-}"
FAILED=0

for entry in "${REPOS[@]}"; do
  id="${entry%%|*}"
  url="${entry#*|}"

  if [[ -n "$FILTER" && "$id" != "$FILTER" ]]; then
    continue
  fi

  target="${UPSTREAM_DIR}/${id}"
  if [[ -d "${target}/.git" ]]; then
    echo "[SKIP] $id already cloned at $target"
  else
    echo "[CLONE] $id <- $url"
    if ! git clone --depth 1 "$url" "$target"; then
      echo "[FAIL] Could not clone $id ($url)" >&2
      FAILED=$((FAILED + 1))
      continue
    fi
  fi

  commit="$(git -C "$target" rev-parse HEAD 2>/dev/null || echo 'unknown')"
  describe="$(git -C "$target" describe --tags --always 2>/dev/null || echo "$commit")"
  lic_file="$(find "$target" -maxdepth 1 -iname 'LICENSE*' -o -iname 'COPYING*' | head -n 1 || true)"
  lic_name="none"
  if [[ -n "$lic_file" && -f "$lic_file" ]]; then
    mkdir -p "${LICENSES_DIR}/${id}"
    cp "$lic_file" "${LICENSES_DIR}/${id}/"
    lic_name="$(basename "$lic_file")"
  fi

  now="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  if ! grep -q "^${id}[[:space:]]" "$MANIFEST_OUT"; then
    printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$id" "$url" "$commit" "$describe" "$lic_name" "$now" >> "$MANIFEST_OUT"
  fi
done

echo "[DONE] Acquisition finished. Manifest: $MANIFEST_OUT (failures: $FAILED)"
exit "$FAILED"
