# Open-Source Licenses & Attribution

All audited upstream repositories retain their original licenses, copyright notices, and attribution files in `licenses/<repo-slug>/` and are cataloged in `repositories/manifest.csv`.

Key license families observed across the 71 cloned repositories:
- **Permissive (MIT / Apache-2.0 / BSD-3-Clause)**: `it-tools`, `trivy`, `nuclei`, `gitleaks`, `age`, `openssl`, `headscale`, `bookstack`, `affine`, `ollama`, `qdrant`, `kanboard`, `wekan`, `worklenz`, `kolibri`, `rocketchat`, `element-x-ios`, `zulip`, `mattermost`.
- **Copyleft / Weak Copyleft (GPL-2.0 / GPL-3.0 / AGPL-3.0 / MPL-2.0)**: `wazuh`, `suricata`, `nmap`, `greenbone-gvmd`, `vaultwarden`, `keepassxc`, `openproject`, `vikunja`, `synapse`, `snipe-it`, `zammad`, `glpi`, `nextcloud-server`, `cryptomator`, `gnupg`, `kiwix-tools`, `mobsf`.

Where upstream licenses are copyleft (GPL/AGPL) or desktop/server-only (Electron, JVM, PHP, Ruby), Aegis integrates them via **Docker backend REST/API adapters** or **clean-room native Swift/Kotlin implementations** rather than linking incompatible code into the mobile app binaries.
