#!/usr/bin/env bash
set -uo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
UPSTREAM_DIR="${ROOT_DIR}/repositories/upstream"
mkdir -p "${UPSTREAM_DIR}"

# Format: slug|url
REPOS=(
  # Cybersecurity & Intrusion Detection
  "wazuh|https://github.com/wazuh/wazuh.git"
  "suricata|https://github.com/OISF/suricata.git"
  "zeek|https://github.com/zeek/zeek.git"
  "nmap|https://github.com/nmap/nmap.git"
  "nuclei|https://github.com/projectdiscovery/nuclei.git"
  "zaproxy|https://github.com/zaproxy/zaproxy.git"
  "greenbone-gvmd|https://github.com/greenbone/gvmd.git"
  "trivy|https://github.com/aquasecurity/trivy.git"
  "gitleaks|https://github.com/gitleaks/gitleaks.git"
  "velociraptor|https://github.com/Velocidex/velociraptor.git"
  "thehive|https://github.com/TheHive-Project/TheHive.git"
  "timesketch|https://github.com/google/timesketch.git"

  # Password Vault & Identity
  "vaultwarden|https://github.com/dani-garcia/vaultwarden.git"
  "bitwarden-clients|https://github.com/bitwarden/clients.git"
  "bitwarden-server|https://github.com/bitwarden/server.git"
  "passbolt_api|https://github.com/Passbolt/passbolt_api.git"
  "psono-server|https://github.com/psono/psono-server.git"
  "keepassxc|https://github.com/keepassxreboot/keepassxc.git"
  "authentik|https://github.com/goauthentik/authentik.git"
  "keycloak|https://github.com/keycloak/keycloak.git"
  "authelia|https://github.com/authelia/authelia.git"
  "kanidm|https://github.com/kanidm/kanidm.git"
  "2fauth|https://github.com/Bubka/2FAuth.git"

  # Project Management
  "openproject|https://github.com/opf/openproject.git"
  "vikunja|https://github.com/go-vikunja/vikunja.git"
  "taiga-back|https://github.com/taigaio/taiga-back.git"
  "leantime|https://github.com/Leantime/leantime.git"
  "plane|https://github.com/makeplane/plane.git"
  "kanboard|https://github.com/kanboard/kanboard.git"
  "wekan|https://github.com/wekan/wekan.git"
  "redmine|https://github.com/redmine/redmine.git"
  "worklenz|https://github.com/Worklenz/worklenz.git"

  # Communication & Offline Messaging
  "bitchat|https://github.com/permissionlesstech/bitchat.git"
  "bitchat-android|https://github.com/permissionlesstech/bitchat-android.git"
  "mattermost|https://github.com/mattermost/mattermost.git"
  "mattermost-mobile|https://github.com/mattermost/mattermost-mobile.git"
  "zulip|https://github.com/zulip/zulip.git"
  "zulip-mobile|https://github.com/zulip/zulip-mobile.git"
  "synapse|https://github.com/element-hq/synapse.git"
  "element-x-ios|https://github.com/element-hq/element-x-ios.git"
  "nextcloud-spreed|https://github.com/nextcloud/spreed.git"
  "rocketchat|https://github.com/RocketChat/Rocket.Chat.git"

  # Offline Knowledge
  "project-nomad|https://github.com/Crosstalk-Solutions/project-nomad.git"
  "kiwix-tools|https://github.com/kiwix/kiwix-tools.git"
  "kolibri|https://github.com/learningequality/kolibri.git"

  # IT Management & HR
  "snipe-it|https://github.com/snipe/snipe-it.git"
  "glpi|https://github.com/glpi-project/glpi.git"
  "zammad|https://github.com/zammad/zammad.git"
  "freescout|https://github.com/freescout-help-desk/freescout.git"
  "orangehrm|https://github.com/orangehrm/orangehrm.git"
  "frappe-hrms|https://github.com/frappe/hrms.git"

  # Documentation & Collaboration
  "bookstack|https://github.com/BookStackApp/BookStack.git"
  "wikijs|https://github.com/requarks/wiki.git"
  "docmost|https://github.com/docmost/docmost.git"
  "nextcloud-server|https://github.com/nextcloud/server.git"
  "appflowy|https://github.com/AppFlowy-IO/AppFlowy.git"
  "affine|https://github.com/toeverything/AFFiNE.git"

  # Privacy, Encryption & Network Utilities
  "cryptomator|https://github.com/cryptomator/cryptomator.git"
  "veracrypt|https://github.com/veracrypt/VeraCrypt.git"
  "gnupg|https://github.com/gpg/gnupg.git"
  "age|https://github.com/FiloSottile/age.git"
  "openssl|https://github.com/openssl/openssl.git"
  "pi-hole|https://github.com/pi-hole/pi-hole.git"
  "headscale|https://github.com/juanfont/headscale.git"

  # Infrastructure, Tools, Backend, Diagram, Mobile Sec, Hardware, AI
  "rackline|https://github.com/7assanyahya/rackline.git"
  "it-tools|https://github.com/CorentinTh/it-tools.git"
  "appwrite|https://github.com/appwrite/appwrite.git"
  "drawio-desktop|https://github.com/jgraph/drawio-desktop.git"
  "mobsf|https://github.com/MobSF/Mobile-Security-Framework-MobSF.git"
  "dolphy-app|https://github.com/unvoiddd/Dolphy-App.git"
  "ollama|https://github.com/ollama/ollama.git"
  "qdrant|https://github.com/qdrant/qdrant.git"
)

FAILED=()
CLONED=0
SKIPPED=0

for entry in "${REPOS[@]}"; do
  slug="${entry%%|*}"
  url="${entry#*|}"
  dest="${UPSTREAM_DIR}/${slug}"

  if [[ -d "${dest}/.git" ]]; then
    echo "[SKIP] ${slug} already cloned"
    ((SKIPPED++))
    continue
  fi

  echo "[CLONE] ${slug} <- ${url}"
  if GIT_TERMINAL_PROMPT=0 git clone --depth 1 --single-branch --quiet "${url}" "${dest}"; then
    ((CLONED++))
  else
    echo "[FAIL] ${slug} (${url})"
    FAILED+=("${slug}|${url}")
    rm -rf "${dest}"
  fi
done

echo ""
echo "=== Summary ==="
echo "Cloned: ${CLONED}, Skipped: ${SKIPPED}, Failed: ${#FAILED[@]}"
if [[ ${#FAILED[@]} -gt 0 ]]; then
  printf 'Failed repos:\n'
  printf '  %s\n' "${FAILED[@]}"
  exit 1
fi
