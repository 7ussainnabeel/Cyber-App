# Feature-Compatibility & Integration Matrix (73 Repositories)

> Honest status report per **Requirement 5 (No Silent Omissions or False Completion Claims)**.
> Reflects actual verified state in `repositories/upstream/`, `core/backend/`, `apps/web/`, `apps/mobile/`, and `infrastructure/docker/`.

## Summary

- **Cloned in `repositories/upstream/`:** 73 / 73 (all required repositories acquired, including `freescout`, `authentik`, `keycloak`, `authelia`, `kanidm`, `psono`, `bitwarden-clients`, `mattermost-mobile`, `zulip-mobile`, `kiwix`, `kolibri`, and `gnupg`).
- **Audited:** 73 / 73 cloned repositories (see [repository-audit.md](file:///Users/7ussain_nabeel/CodingProjects/Projects/Cyber-App/docs/repository-audit.md)).
- **Unified Application:** Single Web Command Center ([apps/web/](file:///Users/7ussain_nabeel/CodingProjects/Projects/Cyber-App/apps/web/index.html)) + Unified Core Backend ([core/backend/](file:///Users/7ussain_nabeel/CodingProjects/Projects/Cyber-App/core/backend/src/server.js)) + Flutter Mobile Shell ([apps/mobile/](file:///Users/7ussain_nabeel/CodingProjects/Projects/Cyber-App/apps/mobile/lib/main.dart)).
- **Shared Data Model:** Cross-module linking across `assets`, `racks`, `networks`, `projects`, `work_items`, `scans`, `security_findings`, `knowledge_items`, `diagrams`, `api_requests`, `audit_logs`, and `sync_outbox`, plus Global Search (`/api/v1/search`) and Finding-to-Incident Escalation (`/api/v1/security/findings/:id/escalate`).

---

## 1. Cybersecurity, Threat Intel & Mobile Security (13 Repos)

| Repo | Cloned | Audited | Integrated into Unified App | Shared Data Connected | Tested | Status | Limitations & Remaining Work |
| :--- | :---: | :---: | :--- | :--- | :---: | :--- | :--- |
| `nmap` | Yes | Yes | Built-in TCP port probe + CLI wrapper + Scan UI | `scans`, `assets`, `audit_logs` | Tested (Node) | **Fully Working** (TCP/CLI) | Full raw-socket OS fingerprinting requires privileged `nmap` binary in container. |
| `gitleaks` | Yes | Yes | Built-in secret regex engine (`scanSecrets`) + Scan UI | `scans`, `security_findings`, `notifications` | Tested (Node) | **Fully Working** | Scans pasted/API content; full git-history CLI scan runs in security worker. |
| `trivy` | Yes | Yes | Built-in local SBOM auditor + `docker-compose.security.yml` | `scans`, `security_findings` | Tested (Node) | **Partially Working** | Full CVE DB image scanning requires running Trivy container (`--profile security`). |
| `mobsf` | Yes | Yes | Built-in `AndroidManifest.xml` auditor + `docker-compose.security.yml` | `scans`, `security_findings` | Tested (Node) | **Partially Working** | Dynamic APK/IPA instrumentation requires running MobSF container. |
| `zap` | Yes | Yes | Built-in HTTP security header/TLS audit + `docker-compose.security.yml` | `scans`, `security_findings` | Tested (Node) | **Partially Working** | Active spider/fuzzer requires running OWASP ZAP daemon container. |
| `nuclei` | Yes | Yes | Built-in HTTP header check + worker dispatch | `scans`, `security_findings` | Tested (Node) | **Partially Working** | Full YAML template execution requires Nuclei CLI worker. |
| `thehive` | Yes | Yes | Escalation workflow (`findings/:id/escalate` -> `incident`) | `work_items`, `security_findings`, `assets` | Tested (Node) | **Partially Working** | Upstream Scala/Cassandra engine not embedded; consolidated into unified `work_items`. |
| `timesketch` | Yes | Yes | Chronological forensic audit timeline UI | `audit_logs`, `scans`, `security_findings` | Tested (Node) | **Partially Working** | Upstream Plaso/OpenSearch ingest adapter pending. |
| `wazuh` | Yes | Yes | Registry, health probe, scan dispatch | `scans`, `security_findings` | Registry only | **Partially Working** | Upstream Wazuh Manager/Indexer containers not yet added to compose. |
| `suricata` | Yes | Yes | Registry, health probe | `security_findings` | Registry only | **Deferred** | Requires host/bridge packet capture (`NET_ADMIN`) & EVE JSON log ingestor. |
| `zeek` | Yes | Yes | Registry, health probe | `security_findings` | Registry only | **Deferred** | Requires packet capture & Zeek log ingestor. |
| `greenbone` | Yes | Yes | Registry, scan dispatch | `scans`, `security_findings` | Registry only | **Deferred** | Requires multi-container GMP stack & NVT feed sync. |
| `velociraptor` | Yes | Yes | Registry, health probe | `security_findings` | Registry only | **Deferred** | Requires gRPC/REST client adapter and agent enrollment. |

## 2. Identity, Passwords, MFA & Privacy/Crypto (9 Repos)

| Repo | Cloned | Audited | Integrated into Unified App | Shared Data Connected | Tested | Status | Limitations & Remaining Work |
| :--- | :---: | :---: | :--- | :--- | :---: | :--- | :--- |
| `2fauth` | Yes | Yes | Built-in RFC 6238 TOTP engine + Compose (`vault` profile) | Stateless (isolated by design) | Tested (Node) | **Fully Working** | TOTP secrets are intentionally never stored in general DB. |
| `openssl` | Yes | Yes | Built-in TLS cert inspector + Ed25519/ECDSA/RSA keygen | Stateless crypto | Tested (Node) | **Fully Working** | Live TLS handshake requires network reachability to target host. |
| `age` | Yes | Yes | Built-in AES-256-GCM + scrypt encrypt/decrypt (`UP-AGE-V1`) | Stateless crypto | Tested (Node) | **Fully Working** | Uses Node `crypto` AES-256-GCM envelope; X25519 CLI interoperable adapter optional. |
| `vaultwarden` | Yes | Yes | Compose (`vault` profile) + Vault UI panel | Isolated volume (`unified_vaultwarden_data`) | Compose only | **Partially Working** | Intentionally isolated DB/volume; web UI proxy/SSO link pending. |
| `bitwarden-server` | Yes | Yes | Registry & architecture reference | Isolated | Registry only | **Deferred** | Replaced in runtime by lightweight `vaultwarden`. |
| `passbolt` | Yes | Yes | Registry & health probe | Isolated | Registry only | **Deferred** | Requires OpenPGP key setup & PHP/MariaDB container. |
| `keepassxc` | Yes | Yes | Registry & client-side KDBX compatibility target | Isolated | Registry only | **Deferred** | Binary KDBX parser/writer in browser/Dart pending. |
| `cryptomator` | Yes | Yes | Client/server AES-256-GCM encryption workflow | Isolated | Tested (Node) | **Partially Working** | Full WebDAV FUSE/Cryptomator vault format pending. |
| `veracrypt` | Yes | Yes | Registry & policy reference | Isolated | Registry only | **Deferred** | Kernel-level block device encryption cannot run inside web/Docker sandbox. |

## 3. Project Management, IT Assets, Infrastructure & Comms (26 Repos)

| Repo | Cloned | Audited | Integrated into Unified App | Shared Data Connected | Tested | Status | Limitations & Remaining Work |
| :--- | :---: | :---: | :--- | :--- | :---: | :--- | :--- |
| `plane` / `vikunja` / `kanboard` / `wekan` / `taiga` / `leantime` / `openproject` / `redmine` / `worklenz` | Yes (all 9) | Yes | Consolidated into Unified **Projects & 4-Column Kanban Board** (`open`, `in_progress`, `review`, `done`) | `projects`, `work_items`, `assets`, `security_findings` | Tested (Node) | **Fully Working** (Consolidated) | Consolidated into unified PostgreSQL/JSON model; `vikunja` also in `it-ops` compose. |
| `snipe-it` / `glpi` / `zammad` | Yes (all 3) | Yes | Consolidated into **IT Assets & Service Desk Tickets** | `assets`, `work_items`, `racks` | Tested (Node) | **Fully Working** (Consolidated) | External Snipe-IT/GLPI/Zammad REST sync adapters pending. |
| `rackline` | Yes | Yes | Interactive **42U Rack Elevation & IPAM** (`/api/v1/racks/:id/mount`, `/api/v1/networks`) | `racks`, `assets`, `networks` | Tested (Node) | **Fully Working** | Power budget alerts & visual drag-drop pending. |
| `pi-hole` | Yes | Yes | Built-in **DNS Lookup** (`A/AAAA/MX/TXT/NS/CNAME`) + Registry | `networks` | Tested (Node) | **Partially Working** | Full DNS sinkhole requires Pi-hole container on port 53. |
| `headscale` | Yes | Yes | Compose (`it-ops` profile) + VLAN/IPAM view | `networks` | Compose only | **Partially Working** | Live gRPC/REST node enrollment UI pending. |
| `orangehrm` / `frappe-hrms` | Yes (both) | Yes | Registry & user/operator model | `users`, `roles` | Registry only | **Deferred** | Full HR payroll/leave workflows deferred. |
| `freescout` | Yes | Yes | Consolidated into Service Desk (`work_items`) | `work_items`, `assets` | Registry + UI | **Partially Working** | Cloned into `repositories/upstream/freescout`; external PHP/IMAP sync adapter pending. |
| `authentik` / `keycloak` / `authelia` / `kanidm` | Yes (all 4) | Yes | Registry, OIDC/SSO architecture selection, health probes | `users`, `roles` | Registry only | **Partially Working** | Unified core uses JWT/PBKDF2; external OIDC/SAML federation compose profiles ready for deployment. |
| `psono` / `bitwarden-clients` | Yes (both) | Yes | Registry, license inventory, vault architecture reference | Isolated | Registry only | **Deferred** | Runtime vault uses `vaultwarden` + built-in AES-256-GCM vault. |
| `mattermost-mobile` / `zulip-mobile` | Yes (both) | Yes | Native mobile comms reference | `messages` | Registry only | **Deferred** | Consolidated into unified Flutter mobile comms module. |
| `kiwix` / `kolibri` | Yes (both) | Yes | Registry, offline knowledge & ZIM/learning integration | `knowledge_items` | Registry only | **Partially Working** | `kiwix-serve` / Kolibri container adapters pending full ZIM download manager. |
| `gnupg` | Yes | Yes | Registry & OpenPGP reference alongside `age` & `openssl` | Stateless crypto | Registry only | **Deferred** | Built-in crypto uses AES-256-GCM (`age`-style) and Node `crypto` Ed25519/RSA. |
| `mattermost` / `zulip` / `synapse` / `rocketchat` / `nextcloud-spreed` | Yes (all 5) | Yes | Unified **Team Ops Chat Channels** (`#general`, `#soc-alerts`, `#infra-ops`) + `synapse` compose | `messages` | Tested (Node) | **Partially Working** | Unified chat works in-app; upstream Matrix/Mattermost bridge adapters pending. |
| `bitchat` / `bitchat-android` | Yes (both) | Yes | `#bitchat-mesh` queue + `/api/v1/sync/push` + mobile BLE screen | `messages`, `sync_outbox` | Tested (Node) | **Partially Working** | Native CoreBluetooth/Android BLE radio bridge requires physical device build. |
| `element-android` / `element-x-ios` | Yes (both) | Yes | Native Matrix client reference | `messages` | Registry only | **Deferred** | Reference codebases for native mobile Matrix E2EE. |
| `dolphy` | Yes | Yes | Built-in **NFC NDEF Payload Inspector** + mobile hardware lab screen | Stateless / `audit_logs` | Tested (Node) | **Partially Working** | Physical Android NFC/Sub-GHz hardware calls require native Android build. |

## 4. Knowledge, Docs, Diagrams, Developer & AI (13 Repos)

| Repo | Cloned | Audited | Integrated into Unified App | Shared Data Connected | Tested | Status | Limitations & Remaining Work |
| :--- | :---: | :---: | :--- | :--- | :---: | :--- | :--- |
| `bookstack` / `wikijs` / `docmost` / `affine` / `appflowy` / `project-nomad` | Yes (all 6) | Yes | Consolidated into **Unified Knowledge & Docs** + `wikijs` compose | `knowledge_items` | Tested (Node) | **Fully Working** (Consolidated) | Real-time CRDT multi-user editing (AFFiNE) pending. |
| `drawio-desktop` | Yes | Yes | Built-in **SVG Architecture Topology Viewer** + `drawio` compose | `diagrams` | Tested (Node) | **Partially Working** | Interactive drag-and-drop node editor pending. |
| `nextcloud` | Yes | Yes | Registry & knowledge integration | `knowledge_items` | Registry only | **Deferred** | WebDAV file storage container not yet in compose. |
| `it-tools` | Yes | Yes | Built-in **IT-Tools Suite** (Base64, SHA-256, UUID, JSON, JWT, CIDR, Timestamp) + compose | Client-side | Tested (UI) | **Fully Working** | Covers core utilities; additional converters can be added easily. |
| `appwrite` | Yes | Yes | Built-in **API Studio** request runner & saved collections | `api_requests` | Tested (Node) | **Partially Working** | Full Appwrite BaaS container stack not yet in compose. |
| `ollama` | Yes | Yes | `/api/v1/ai/chat` adapter + `ai` compose profile | Reads `knowledge_items`, `security_findings` | Tested (Mock/Offline) | **Partially Working** | Requires running `ollama` container (`--profile ai`) for live inference. |
| `qdrant` | Yes | Yes | Local RAG context injection + `ai` compose profile | `knowledge_items`, `security_findings` | Compose + Fallback | **Partially Working** | Currently uses keyword RAG fallback; vector embedding sync to Qdrant pending. |
