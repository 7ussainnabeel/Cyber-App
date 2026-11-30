# Repository Manifest

> **Phase 1 Deliverable** — Inventory of all upstream open-source repositories and platform SDKs referenced in the platform specification.
> **Audit Note:** Upstream URLs and integration roles are cataloged from the platform specification. Live upstream inspection (commit pinning, exact dependency trees, and `LICENSE` file verification) is marked as pending until network-enabled acquisition.

## Status Legend

- `Audited` — Source, license, dependencies, and integration strategy reviewed.
- `Planned` — Scheduled for implementation in a subsequent phase.
- `In development` — Active integration work underway.
- `Implemented` — Code/adapter integrated into monorepo.
- `Tested` — Automated/manual tests executed.
- `Verified` — End-to-end verified on target hardware/profile.
- `Unsupported` — Not supported on a given platform (documented in compatibility matrix).
- `Blocked` — Waiting on upstream, hardware, or dependency resolution.

---

## 1. Cybersecurity & Network Security

| Component | Upstream URL | Primary Role | Integration Strategy | Status |
| :--- | :--- | :--- | :--- | :--- |
| **Wazuh** | https://github.com/wazuh/wazuh | SIEM, endpoint security, event management, alerts | Container / API adapter | Planned |
| **Suricata** | https://github.com/OISF/suricata | Network IDS/IPS, NSM | Container / log & alert adapter | Planned |
| **Zeek** | https://github.com/zeek/zeek | Network traffic & protocol analysis | Container / log adapter | Planned |
| **Nmap** | https://github.com/nmap/nmap | Authorized host/port/service discovery | CLI worker / authorized job adapter | Planned |
| **Greenbone / OpenVAS** | https://github.com/greenbone | Vulnerability assessment & scanning | Container / GMP API adapter | Planned |
| **OWASP ZAP** | https://github.com/zaproxy/zaproxy | Authorized web app security testing | Container / REST API adapter | Planned |
| **Nuclei** | https://github.com/projectdiscovery/nuclei | Template-based vulnerability detection | CLI worker / JSON output adapter | Planned |
| **Trivy** | https://github.com/aquasecurity/trivy | Container, dependency, filesystem scanning | CLI worker / SBOM & vuln adapter | Planned |
| **Gitleaks** | https://github.com/gitleaks/gitleaks | Secret scanning & repo security auditing | CLI worker / SARIF adapter | Planned |
| **Velociraptor** | https://github.com/Velocidex/velociraptor | Endpoint investigation & digital forensics | Container / gRPC-REST adapter | Planned |
| **TheHive** | https://github.com/TheHive-Project/TheHive | Security incident response platform | Container / REST API adapter | Planned |
| **Timesketch** | https://github.com/google/timesketch | Collaborative forensic timeline analysis | Container / REST API adapter | Planned |

## 2. Mobile Security

| Component | Upstream URL | Primary Role | Integration Strategy | Status |
| :--- | :--- | :--- | :--- | :--- |
| **MobSF** | https://github.com/MobSF/Mobile-Security-Framework-MobSF | Static/dynamic mobile app security analysis | Dedicated container + REST API adapter | Planned |

## 3. Password Managers, Identity & MFA

| Component | Upstream URL | Primary Role | Integration Strategy | Status |
| :--- | :--- | :--- | :--- | :--- |
| **Vaultwarden** | https://github.com/dani-garcia/vaultwarden | Lightweight Bitwarden-compatible vault server | Isolated container + separate vault DB | Planned |
| **Bitwarden Server** | https://github.com/bitwarden/server.git | Full Bitwarden server reference | Reference / evaluation | Planned |
| **Passbolt** | https://github.com/Passbolt/passbolt_api | Team password manager | Evaluation / optional adapter | Planned |
| **Psono** | https://github.com/psono | Enterprise password manager | Evaluation / optional adapter | Planned |
| **Authentik** | https://github.com/goauthentik/authentik | SSO, OIDC/SAML IdP, MFA | Container / OIDC primary IdP | Planned |
| **Keycloak** | https://github.com/keycloak | Enterprise IAM / OIDC IdP | Alternative IdP evaluation | Planned |
| **Authelia** | https://github.com/authelia/authelia | Lightweight 2FA/SSO portal | Lightweight profile evaluation | Planned |
| **Kanidm** | https://github.com/kanidm/kanidm | Rust identity & authentication server | Evaluation | Planned |
| **KeePassXC** | https://github.com/keepassxreboot/keepassxc | Offline KDBX vault compatibility | Format/import adapter | Planned |
| **2FAuth** | https://github.com/Bubka/2FAuth.git | Self-hosted TOTP/HOTP authenticator vault | Isolated container + REST API adapter | Planned |

## 4. Project Management

| Component | Upstream URL | Primary Role | Integration Strategy | Status |
| :--- | :--- | :--- | :--- | :--- |
| **OpenProject** | https://github.com/opf/openproject | Enterprise project management | Evaluation | Planned |
| **Vikunja** | https://github.com/go-vikunja/vikunja | Lightweight task & project management | Container / API adapter candidate | Planned |
| **Taiga** | https://github.com/taigaio/taiga | Agile project management | Evaluation | Planned |
| **Leantime** | https://github.com/Leantime/leantime | Strategy & project management | Evaluation | Planned |
| **Plane** | https://github.com/makeplane/plane | Modern issue & sprint management | Container / API adapter candidate | Planned |
| **Kanboard** | https://github.com/kanboard/kanboard | Minimal Kanban board | Lightweight RPi candidate | Planned |
| **WeKan** | https://github.com/wekan/wekan | Open-source Kanban | Evaluation | Planned |
| **Redmine** | https://github.com/redmine/redmine | Issue tracking | Evaluation | Planned |
| **Worklenz** | https://github.com/Worklenz/worklenz | Project & resource management | Evaluation | Planned |

## 5. Communication & Mesh

| Component | Upstream URL | Primary Role | Integration Strategy | Status |
| :--- | :--- | :--- | :--- | :--- |
| **BitChat (iOS/macOS)** | https://github.com/permissionlesstech/bitchat | BLE mesh offline messaging | Native Apple bridge (`native/ios`, `native/macos`) | Planned |
| **BitChat (Android)** | https://github.com/permissionlesstech/bitchat-android | BLE mesh offline messaging | Native Android bridge (`native/android`) | Planned |
| **Mattermost** | https://github.com/mattermost/mattermost | Team messaging | Container / API adapter | Planned |
| **Mattermost Mobile** | https://github.com/mattermost/mattermost-mobile | Mobile client reference | Reference / deep-link or SDK | Planned |
| **Zulip** | https://github.com/zulip/zulip | Threaded team chat | Evaluation | Planned |
| **Zulip Mobile** | https://github.com/zulip/zulip-mobile | Mobile client reference | Reference | Planned |
| **Synapse (Matrix)** | https://github.com/element-hq/synapse | Federated E2EE messaging server | Container / Matrix Client-Server API | Planned |
| **Element Android** | https://github.com/element-hq/element-android | Android Matrix client reference | Reference / SDK | Planned |
| **Element X iOS** | https://github.com/element-hq/element-x-ios | iOS Matrix client reference | Reference / SDK | Planned |
| **Nextcloud Talk** | https://github.com/nextcloud/spreed | Self-hosted audio/video & chat | Optional Nextcloud integration | Planned |
| **Rocket.Chat** | https://github.com/RocketChat/Rocket.Chat | Team communication | Evaluation | Planned |

## 6. Offline Knowledge & IT Management

| Component | Upstream URL | Primary Role | Integration Strategy | Status |
| :--- | :--- | :--- | :--- | :--- |
| **Project NOMAD** | https://github.com/Crosstalk-Solutions/project-nomad | Offline knowledge & survival/tech resources | Container / local sync & reader module | Planned |
| **Snipe-IT** | https://github.com/snipe/snipe-it | IT asset management | Container / REST API adapter | Planned |
| **GLPI** | https://github.com/glpi-project/glpi | ITSM & asset management | Evaluation | Planned |
| **Zammad** | https://github.com/zammad/zammad | Helpdesk & ticketing | Container / REST API adapter | Planned |
| **FreeScout** | https://github.com/freescout/freescout | Lightweight helpdesk | Lightweight RPi candidate | Planned |
| **OrangeHRM** | https://github.com/orangehrm/orangehrm | HR management | Evaluation | Planned |
| **Frappe HRMS** | https://github.com/frappe/hrms | HR & operations | Evaluation | Planned |

## 7. Documentation, Diagrams & Collaboration

| Component | Upstream URL | Primary Role | Integration Strategy | Status |
| :--- | :--- | :--- | :--- | :--- |
| **BookStack** | https://github.com/BookStackApp/BookStack | Structured wiki & documentation | Evaluation | Planned |
| **Wiki.js** | https://github.com/requarks/wiki | Markdown documentation wiki | Evaluation | Planned |
| **Docmost** | https://github.com/docmost/docmost | Collaborative wiki & docs | Evaluation | Planned |
| **Nextcloud** | https://github.com/nextcloud/server | Self-hosted files & collaboration | Container / WebDAV & OCS adapter | Planned |
| **AppFlowy** | https://github.com/AppFlowy-IO/AppFlowy | Local-first workspace | Evaluation | Planned |
| **AFFiNE** | https://github.com/toeverything/AFFiNE | Collaborative docs, whiteboards, knowledge | Resource-assessed container + workspace adapter | Planned |
| **draw.io Desktop** | https://github.com/jgraph/drawio-desktop | Offline-first diagramming studio | Embedded/adapted web & desktop editor | Planned |

## 8. Privacy, Networking, Infrastructure & Developer Utilities

| Component | Upstream URL | Primary Role | Integration Strategy | Status |
| :--- | :--- | :--- | :--- | :--- |
| **Cryptomator** | https://github.com/cryptomator/cryptomator | Client-side file encryption | Library / format compatibility | Planned |
| **VeraCrypt** | https://github.com/veracrypt/VeraCrypt | Volume encryption | Desktop/CLI integration where supported | Planned |
| **GnuPG** | https://github.com/GnuPG | PGP encryption & signing | CLI / library integration | Planned |
| **age** | https://github.com/FiloSottile/age | Modern file encryption (backups/secrets) | CLI / library integration | Planned |
| **OpenSSL** | https://github.com/openssl/openssl | TLS/PKI & cryptographic primitives | System library | Planned |
| **Pi-hole** | https://github.com/pi-hole/pi-hole | DNS sinkhole & network ad/tracker blocking | Container / DNS & API adapter | Planned |
| **Headscale** | https://github.com/juanfont/headscale | Self-hosted Tailscale control server | Container / CLI & API adapter | Planned |
| **Ollama** | https://github.com/ollama/ollama | Local LLM inference server | Container / REST API adapter | Planned |
| **Qdrant** | https://github.com/qdrant/qdrant | Vector database for RAG & knowledge search | Container / REST & gRPC adapter | Planned |
| **Rackline** | https://github.com/7assanyahya/rackline | Infrastructure & rack management | Container / API & source adapter | Planned |
| **IT-Tools** | https://github.com/CorentinTh/it-tools.git | Developer & IT utilities collection | Embedded web module / native port | Planned |
| **Appwrite** | https://github.com/appwrite/appwrite.git | BaaS evaluation (auth, DB, storage, functions) | Architecture evaluation (Phase 3) | Planned |

## 9. Hardware Lab & Native Platform SDKs

| Component | Upstream URL | Primary Role | Integration Strategy | Status |
| :--- | :--- | :--- | :--- | :--- |
| **Dolphy App** | https://github.com/unvoiddd/Dolphy-App | Android hardware & wireless lab | Native Android module (`native/android`) | Planned |
| **Apple Foundation Models** | https://developer.apple.com/documentation/foundationmodels | On-device Apple Intelligence models | Native Swift bridge (`native/ios`, `native/macos`) | Planned |
| **Apple App Intents** | https://developer.apple.com/documentation/appintents | Siri / Shortcuts / system intents | Native Swift bridge (`native/ios`, `native/macos`) | Planned |
| **Apple Intelligence** | https://developer.apple.com/documentation/technologyoverviews/apple-intelligence | System AI capabilities | Native Swift bridge (`native/ios`, `native/macos`) | Planned |
| **Apple Vision** | https://developer.apple.com/documentation/vision | On-device OCR & image analysis | Native Swift bridge (`native/ios`, `native/macos`) | Planned |
| **Apple Core ML** | https://developer.apple.com/documentation/coreml | On-device ML inference | Native Swift bridge (`native/ios`, `native/macos`) | Planned |
