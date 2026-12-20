# Upstream Repository Audit

Total audited repositories: **72**

All upstream sources are cloned into `repositories/upstream/<slug>` (excluded from git commits via `.gitignore` to keep the monorepo lightweight, reproducible via `scripts/clone_upstream.sh`). Original license files are preserved in `licenses/<slug>/`.

### `wazuh`
- **Source**: https://github.com/wazuh/wazuh
- **Commit / Tag**: `ce5e4b5` (`ce5e4b5`)
- **License**: `AGPL-3.0`
- **Detected Stack**: Mixed/Custom (Spec: C / Python / Shell)
- **Top-level Directories**: `api`, `docs`, `etc`, `framework`, `packages`, `ruleset`, `src`, `tests`, `tools`, `wodles`
- **Integration Strategy**: Docker backend + mobile alert/agent client
- **Backend Required**: Yes (Cybersecurity profile)
- **Known Limitations**: Full manager/indexer requires x86_64/arm64 Linux host with >=4GB RAM

### `suricata`
- **Source**: https://github.com/OISF/suricata
- **Commit / Tag**: `1699232` (`1699232`)
- **License**: `GPL-2.0`
- **Detected Stack**: Mixed/Custom (Spec: C / Rust)
- **Top-level Directories**: `benches`, `doc`, `ebpf`, `etc`, `examples`, `git-templates`, `lua`, `plugins`, `python`, `qa`, `rules`, `rust`
- **Integration Strategy**: Docker backend (host net/AF_PACKET) + mobile alert viewer
- **Backend Required**: Yes (Network Monitoring profile)
- **Known Limitations**: Requires host network interface & CAP_NET_RAW/CAP_NET_ADMIN on Linux

### `zeek`
- **Source**: https://github.com/zeek/zeek
- **Commit / Tag**: `13366d6` (`13366d6`)
- **License**: `BSD-3-Clause`
- **Detected Stack**: C/C++, C/C++/Make (Spec: C++ / Zeek Script)
- **Top-level Directories**: `auxil`, `ci`, `cmake`, `cmake_templates`, `doc`, `docker`, `man`, `scripts`, `src`, `testing`, `tools`, `vcpkg-triplets`
- **Integration Strategy**: Docker backend (host net) + mobile log/conn viewer
- **Backend Required**: Yes (Network Monitoring profile)
- **Known Limitations**: Requires host network interface & packet capture privileges

### `nmap`
- **Source**: https://github.com/nmap/nmap
- **Commit / Tag**: `049fc8a` (`049fc8a`)
- **License**: `See LICENSE`
- **Detected Stack**: Mixed/Custom (Spec: C / C++ / Lua)
- **Top-level Directories**: `docs`, `fuzz`, `libdnet-stripped`, `liblinear`, `liblua`, `libnetutil`, `libpcap`, `libpcre`, `libssh2`, `libz`, `m4`, `macosx`
- **Integration Strategy**: Backend scan runner + mobile authorized scan launcher
- **Backend Required**: Yes (for full Nmap); local TCP port probe on mobile
- **Known Limitations**: Raw SYN/OS scans require Linux backend privileges; mobile restricted to connect()

### `nuclei`
- **Source**: https://github.com/projectdiscovery/nuclei
- **Commit / Tag**: `54543f7` (`54543f7`)
- **License**: `MIT`
- **Detected Stack**: Go, C/C++/Make, Docker (Spec: Go)
- **Top-level Directories**: `cmd`, `examples`, `helm`, `internal`, `lib`, `pkg`, `static`
- **Integration Strategy**: Docker backend job runner + mobile template/finding viewer
- **Backend Required**: Yes (Cybersecurity profile)
- **Known Limitations**: Active template scanning runs on backend with explicit target authorization

### `zaproxy`
- **Source**: https://github.com/zaproxy/zaproxy
- **Commit / Tag**: `ea2109e` (`w2026-12-14`)
- **License**: `Apache-2.0`
- **Detected Stack**: Kotlin/Gradle (Spec: Java)
- **Top-level Directories**: `buildSrc`, `docker`, `docs`, `examples`, `gradle`, `python`, `snap`, `zap`
- **Integration Strategy**: Docker backend daemon API + mobile scan/alert console
- **Backend Required**: Yes (Cybersecurity profile)
- **Known Limitations**: JVM DAST engine too heavy for mobile; runs in Docker

### `greenbone-gvmd`
- **Source**: https://github.com/greenbone/gvmd
- **Commit / Tag**: `59497a0` (`59497a0`)
- **License**: `AGPL-3.0`
- **Detected Stack**: C/C++ (Spec: C)
- **Top-level Directories**: `cmake`, `config`, `docs`, `src`, `tools`
- **Integration Strategy**: Docker Greenbone Community stack + mobile GMP/API adapter
- **Backend Required**: Yes (Cybersecurity profile)
- **Known Limitations**: Requires >=4GB RAM and NVT feed sync on Linux backend

### `trivy`
- **Source**: https://github.com/aquasecurity/trivy
- **Commit / Tag**: `d44b6ba` (`d44b6ba`)
- **License**: `Apache-2.0`
- **Detected Stack**: Go, Docker (Spec: Go)
- **Top-level Directories**: `brand`, `ci`, `cmd`, `contrib`, `docs`, `e2e`, `examples`, `helm`, `integration`, `internal`, `magefiles`, `misc`
- **Integration Strategy**: Docker backend scanner + mobile SBOM/CVE report viewer
- **Backend Required**: Yes (Cybersecurity profile)
- **Known Limitations**: Container/FS scanning runs on backend

### `gitleaks`
- **Source**: https://github.com/gitleaks/gitleaks
- **Commit / Tag**: `5f6ec56` (`5f6ec56`)
- **License**: `MIT`
- **Detected Stack**: Go, C/C++/Make, Docker (Spec: Go)
- **Top-level Directories**: `cmd`, `config`, `detect`, `logging`, `regexp`, `report`, `report_templates`, `scripts`, `sources`, `testdata`, `version`
- **Integration Strategy**: Backend scanner + mobile local text/snippet secret pattern check
- **Backend Required**: Optional (local regex + backend repo scan)
- **Known Limitations**: Full git history scanning requires backend or local repo access

### `velociraptor`
- **Source**: https://github.com/Velocidex/velociraptor
- **Commit / Tag**: `ee39d57` (`ee39d57`)
- **License**: `AGPL-3.0`
- **Detected Stack**: Go, C/C++/Make (Spec: Go)
- **Top-level Directories**: `Docker`, `accessors`, `acls`, `actions`, `api`, `artifacts`, `bin`, `build`, `config`, `constants`, `crypto`, `datastore`
- **Integration Strategy**: Docker backend server + mobile hunt/alert viewer
- **Backend Required**: Yes (Cybersecurity profile)
- **Known Limitations**: Endpoint agents run on managed hosts, not iOS/Android

### `thehive`
- **Source**: https://github.com/TheHive-Project/TheHive
- **Commit / Tag**: `d390a03` (`d390a03`)
- **License**: `AGPL-3.0`
- **Detected Stack**: Mixed/Custom (Spec: Scala / Play)
- **Top-level Directories**: `ScalliGraph`, `app`, `client`, `client-common`, `conf`, `cortex`, `dto`, `frontend`, `images`, `lib`, `migration`, `misp`
- **Integration Strategy**: Docker backend + mobile case/alert triage client
- **Backend Required**: Yes (Cybersecurity profile)
- **Known Limitations**: Requires Cassandra/ES or configured backend DB

### `timesketch`
- **Source**: https://github.com/google/timesketch
- **Commit / Tag**: `857504e` (`857504e`)
- **License**: `Apache-2.0`
- **Detected Stack**: JS/TS, Python (Spec: Python / TypeScript)
- **Top-level Directories**: `api_client`, `cli_client`, `config`, `contrib`, `data`, `docker`, `docs`, `end_to_end_tests`, `importer_client`, `notebooks`, `tests`, `timesketch`
- **Integration Strategy**: Docker backend + mobile timeline viewer
- **Backend Required**: Yes (Cybersecurity profile)
- **Known Limitations**: Requires OpenSearch backend

### `vaultwarden`
- **Source**: https://github.com/dani-garcia/vaultwarden
- **Commit / Tag**: `f92e253` (`f92e253`)
- **License**: `AGPL-3.0`
- **Detected Stack**: Rust, Docker (Spec: Rust)
- **Top-level Directories**: `docker`, `macros`, `migrations`, `playwright`, `resources`, `src`, `tools`
- **Integration Strategy**: Docker backend vault server + native zero-knowledge mobile client
- **Backend Required**: Optional (local encrypted vault works offline)
- **Known Limitations**: Sync requires Vaultwarden backend

### `bitwarden-clients`
- **Source**: https://github.com/bitwarden/clients
- **Commit / Tag**: `f16227f` (`f16227f`)
- **License**: `GPL`
- **Detected Stack**: JS/TS (Spec: TypeScript / Angular)
- **Top-level Directories**: `apps`, `bitwarden_license`, `docs`, `e2e`, `libs`, `scripts`
- **Integration Strategy**: Protocol/crypto reference for native Swift/Kotlin zero-knowledge vault
- **Backend Required**: Optional
- **Known Limitations**: GPL-3.0/Bitwarden license; implemented natively in Swift/Kotlin

### `bitwarden-server`
- **Source**: https://github.com/bitwarden/server
- **Commit / Tag**: `416c90a` (`416c90a`)
- **License**: `AGPL-3.0`
- **Detected Stack**: Mixed/Custom (Spec: C# / .NET)
- **Top-level Directories**: `AppHost`, `bitwarden_license`, `dev`, `perf`, `src`, `test`, `util`
- **Integration Strategy**: Reference only; Vaultwarden chosen for lightweight self-hosted backend
- **Backend Required**: N/A (superseded by Vaultwarden)
- **Known Limitations**: Heavy MSSQL/.NET stack; Vaultwarden is lighter

### `passbolt_api`
- **Source**: https://github.com/Passbolt/passbolt_api
- **Commit / Tag**: `c77ea0a` (`v5.19.0`)
- **License**: `AGPL-3.0`
- **Detected Stack**: JS/TS, PHP (Spec: PHP / CakePHP)
- **Top-level Directories**: `bin`, `config`, `plugins`, `resources`, `scripts`, `src`, `templates`, `tests`, `tmp`, `webroot`
- **Integration Strategy**: Optional REST/OpenPGP adapter
- **Backend Required**: Optional
- **Known Limitations**: AGPL-3.0; Vaultwarden is primary vault backend

### `psono-server`
- **Source**: https://github.com/psono/psono-server
- **Commit / Tag**: `72cb250` (`72cb250`)
- **License**: `Apache-2.0`
- **Detected Stack**: Python (Spec: Python / Django)
- **Top-level Directories**: `configs`, `examples`, `psono`, `var`
- **Integration Strategy**: Reference / optional adapter
- **Backend Required**: Optional
- **Known Limitations**: Apache-2.0; Vaultwarden is primary vault backend

### `keepassxc`
- **Source**: https://github.com/keepassxreboot/keepassxc
- **Commit / Tag**: `ba97817` (`ba97817`)
- **License**: `GPL-3.0`
- **Detected Stack**: C/C++ (Spec: C++ / Qt)
- **Top-level Directories**: `cmake`, `docs`, `share`, `snap`, `src`, `tests`, `utils`, `vcpkg`
- **Integration Strategy**: KDBX format reference; native encrypted local vault + KDBX import/export
- **Backend Required**: No (100% offline)
- **Known Limitations**: GPL-2.0/3.0; native Swift/Kotlin KDBX-compatible parser/adapter

### `authentik`
- **Source**: https://github.com/goauthentik/authentik
- **Commit / Tag**: `e3adcab` (`e3adcab`)
- **License**: `MIT`
- **Detected Stack**: Rust, Go, JS/TS, Python, C/C++/Make (Spec: Python / Go / TS)
- **Top-level Directories**: `authentik`, `blueprints`, `cmd`, `internal`, `lifecycle`, `locale`, `packages`, `schemas`, `scripts`, `src`, `tests`, `web`
- **Integration Strategy**: Primary optional IdP/OIDC/SSO in Docker backend
- **Backend Required**: Yes (Core/Identity profile)
- **Known Limitations**: Mobile authenticates via OIDC PKCE

### `keycloak`
- **Source**: https://github.com/keycloak/keycloak
- **Commit / Tag**: `dcb5aa68` (`nightly`)
- **License**: `Apache-2.0`
- **Detected Stack**: Mixed/Custom (Spec: Java)
- **Top-level Directories**: `adapters`, `authz`, `authzen`, `boms`, `common`, `core`, `crypto`, `dependencies`, `distribution`, `docs`, `federation`, `integration`
- **Integration Strategy**: Alternative OIDC IdP adapter
- **Backend Required**: Optional
- **Known Limitations**: Heavier JVM footprint than Authentik/Authelia

### `authelia`
- **Source**: https://github.com/authelia/authelia
- **Commit / Tag**: `6e25448` (`6e25448`)
- **License**: `Apache-2.0`
- **Detected Stack**: Go, Docker (Spec: Go / TypeScript)
- **Top-level Directories**: `LICENSES`, `api`, `cmd`, `docs`, `examples`, `experimental`, `internal`, `web`
- **Integration Strategy**: Lightweight 2FA/SSO reverse-proxy auth option
- **Backend Required**: Optional
- **Known Limitations**: Pairs with Traefik/Nginx gateway

### `kanidm`
- **Source**: https://github.com/kanidm/kanidm
- **Commit / Tag**: `99a36e2` (`99a36e2`)
- **License**: `AGPL-3.0`
- **Detected Stack**: Rust, C/C++/Make (Spec: Rust)
- **Top-level Directories**: `artwork`, `book`, `examples`, `libs`, `platform`, `proto`, `pykanidm`, `rlm_kanidm`, `scripts`, `server`, `tools`, `unix_integration`
- **Integration Strategy**: Reference / optional OIDC/WebAuthn IdP
- **Backend Required**: Optional
- **Known Limitations**: Rust-based identity provider

### `2fauth`
- **Source**: https://github.com/Bubka/2FAuth
- **Commit / Tag**: `b3180c8` (`v9.1.0`)
- **License**: `AGPL-3.0`
- **Detected Stack**: JS/TS, PHP, Docker (Spec: PHP / Laravel)
- **Top-level Directories**: `app`, `bootstrap`, `config`, `database`, `docker`, `docs`, `public`, `resources`, `routes`, `storage`, `tests`
- **Integration Strategy**: Native RFC 6238/4226 TOTP/HOTP engine + optional 2FAuth API sync
- **Backend Required**: Optional (offline TOTP/HOTP works locally)
- **Known Limitations**: TOTP seeds isolated in Keychain/Keystore

### `openproject`
- **Source**: https://github.com/opf/openproject
- **Commit / Tag**: `4d6730fa` (`4d6730fa`)
- **License**: `GPL-3.0`
- **Detected Stack**: JS/TS, Ruby (Spec: Ruby on Rails / Angular)
- **Top-level Directories**: `app`, `bin`, `config`, `db`, `docker`, `docs`, `extensions`, `extra`, `files`, `frontend`, `help`, `lib`
- **Integration Strategy**: Primary optional PM backend + native offline-first PM module
- **Backend Required**: Optional (local PM works offline)
- **Known Limitations**: GPL-3.0; integrated via REST APIv3

### `vikunja`
- **Source**: https://github.com/go-vikunja/vikunja
- **Commit / Tag**: `f2589f4` (`f2589f4`)
- **License**: `AGPL-3.0`
- **Detected Stack**: Go, Docker (Spec: Go / Vue)
- **Top-level Directories**: `build`, `contrib`, `desktop`, `examples`, `frontend`, `pkg`, `rest`, `ruleguard`, `veans`
- **Integration Strategy**: Lightweight PM backend option + API adapter
- **Backend Required**: Optional
- **Known Limitations**: AGPL-3.0

### `taiga-back`
- **Source**: https://github.com/taigaio/taiga-back
- **Commit / Tag**: `a141a83` (`a141a83`)
- **License**: `GPL-3.0`
- **Detected Stack**: Python (Spec: Python / Django)
- **Top-level Directories**: `docker`, `docs`, `scripts`, `settings`, `taiga`, `tests`
- **Integration Strategy**: Reference / Scrum adapter
- **Backend Required**: Optional
- **Known Limitations**: MPL-2.0

### `leantime`
- **Source**: https://github.com/Leantime/leantime
- **Commit / Tag**: `e999add` (`e999add`)
- **License**: `AGPL-3.0`
- **Detected Stack**: JS/TS, PHP, C/C++/Make (Spec: PHP)
- **Top-level Directories**: `app`, `bin`, `bootstrap`, `config`, `database`, `helm`, `public`, `storage`, `tests`, `types`, `userfiles`
- **Integration Strategy**: Reference / adapter
- **Backend Required**: Optional
- **Known Limitations**: AGPL-3.0

### `plane`
- **Source**: https://github.com/makeplane/plane
- **Commit / Tag**: `08190e9` (`08190e9`)
- **License**: `AGPL-3.0`
- **Detected Stack**: JS/TS (Spec: Python / Next.js)
- **Top-level Directories**: `apps`, `deployments`, `docs`, `packages`
- **Integration Strategy**: Reference / adapter
- **Backend Required**: Optional
- **Known Limitations**: AGPL-3.0

### `kanboard`
- **Source**: https://github.com/kanboard/kanboard
- **Commit / Tag**: `a89024d` (`a89024d`)
- **License**: `MIT`
- **Detected Stack**: PHP, C/C++/Make, Docker (Spec: PHP)
- **Top-level Directories**: `app`, `assets`, `custom-hooks`, `data`, `docker`, `libs`, `plugins`, `tests`, `vendor`
- **Integration Strategy**: Lightweight Kanban API adapter
- **Backend Required**: Optional
- **Known Limitations**: MIT

### `wekan`
- **Source**: https://github.com/wekan/wekan
- **Commit / Tag**: `f11c35f` (`v13.74`)
- **License**: `MIT`
- **Detected Stack**: JS/TS, Docker (Spec: JavaScript / Meteor)
- **Top-level Directories**: `client`, `config`, `docs`, `imports`, `meta`, `models`, `npm-packages`, `old-CHANGELOG`, `openapi`, `packages`, `private`, `public`
- **Integration Strategy**: Reference / adapter
- **Backend Required**: Optional
- **Known Limitations**: MIT

### `redmine`
- **Source**: https://github.com/redmine/redmine
- **Commit / Tag**: `c14e99a` (`c14e99a`)
- **License**: `GPL-2.0`
- **Detected Stack**: JS/TS, Ruby (Spec: Ruby on Rails)
- **Top-level Directories**: `app`, `bin`, `config`, `db`, `doc`, `extra`, `files`, `lib`, `log`, `plugins`, `public`, `test`
- **Integration Strategy**: Reference / REST API adapter
- **Backend Required**: Optional
- **Known Limitations**: GPL-2.0

### `worklenz`
- **Source**: https://github.com/Worklenz/worklenz
- **Commit / Tag**: `30c433e` (`v3.4.6`)
- **License**: `AGPL-3.0`
- **Detected Stack**: Mixed/Custom (Spec: TypeScript / Node)
- **Top-level Directories**: `addons`, `docker`, `docs`, `nginx`, `scripts`, `security`, `worklenz-backend`, `worklenz-client-portal`, `worklenz-frontend`
- **Integration Strategy**: Reference / adapter
- **Backend Required**: Optional
- **Known Limitations**: MIT

### `bitchat`
- **Source**: https://github.com/permissionlesstech/bitchat
- **Commit / Tag**: `465d963` (`v2.2.3`)
- **License**: `See LICENSE`
- **Detected Stack**: Swift (Spec: Swift)
- **Top-level Directories**: `Configs`, `bitchat`, `bitchat.xcodeproj`, `bitchatNotificationServiceExtension`, `bitchatShareExtension`, `bitchatTests`, `docs`, `localPackages`, `push-gateway`, `relays`, `scripts`
- **Integration Strategy**: Direct native Swift/CoreBluetooth BLE mesh integration
- **Backend Required**: No (100% offline BLE)
- **Known Limitations**: Background BLE advertising/scanning subject to iOS restrictions

### `bitchat-android`
- **Source**: https://github.com/permissionlesstech/bitchat-android
- **Commit / Tag**: `2c5a68c` (`2c5a68c`)
- **License**: `MIT`
- **Detected Stack**: Kotlin/Gradle (Spec: Kotlin)
- **Top-level Directories**: `app`, `docs`, `fastlane`, `gradle`, `tools`, `wear`
- **Integration Strategy**: Direct native Kotlin/Android BLE mesh integration
- **Backend Required**: No (100% offline BLE)
- **Known Limitations**: Requires Android BLE & Nearby/Location permissions

### `mattermost`
- **Source**: https://github.com/mattermost/mattermost
- **Commit / Tag**: `681411d0` (`681411d0`)
- **License**: `AGPL-3.0`
- **Detected Stack**: Mixed/Custom (Spec: Go / React)
- **Top-level Directories**: `api`, `docs`, `e2e-tests`, `i18n`, `server`, `tools`, `webapp`
- **Integration Strategy**: Optional team messaging backend
- **Backend Required**: Yes (Collaboration profile)
- **Known Limitations**: Mobile uses native REST/WebSocket client

### `mattermost-mobile`
- **Source**: https://github.com/mattermost/mattermost-mobile
- **Commit / Tag**: `a014914` (`a014914`)
- **License**: `Apache-2.0`
- **Detected Stack**: JS/TS, Ruby (Spec: TypeScript / React Native)
- **Top-level Directories**: `android`, `app`, `assets`, `build`, `detox`, `docs`, `eslint`, `fastlane`, `ios`, `libraries`, `patches`, `scripts`
- **Integration Strategy**: API/protocol reference only (RN prohibited)
- **Backend Required**: N/A
- **Known Limitations**: React Native prohibited; native Swift/Kotlin UI built

### `zulip`
- **Source**: https://github.com/zulip/zulip
- **Commit / Tag**: `195f978` (`195f978`)
- **License**: `Apache-2.0`
- **Detected Stack**: JS/TS, Python (Spec: Python / Django)
- **Top-level Directories**: `analytics`, `api_docs`, `confirmation`, `corporate`, `docs`, `locale`, `patches`, `pgroonga`, `puppet`, `scripts`, `starlight_help`, `static`
- **Integration Strategy**: Optional threaded chat backend adapter
- **Backend Required**: Optional
- **Known Limitations**: Apache-2.0

### `zulip-mobile`
- **Source**: https://github.com/zulip/zulip-mobile
- **Commit / Tag**: `d7cf6da` (`d7cf6da`)
- **License**: `Apache-2.0`
- **Detected Stack**: JS/TS (Spec: TypeScript / React Native)
- **Top-level Directories**: `android`, `docs`, `fastlane`, `flow-typed`, `ios`, `jest`, `src`, `static`, `tools`, `types`
- **Integration Strategy**: API/protocol reference only (RN prohibited)
- **Backend Required**: N/A
- **Known Limitations**: React Native prohibited

### `synapse`
- **Source**: https://github.com/element-hq/synapse
- **Commit / Tag**: `2c2045f` (`2c2045f`)
- **License**: `AGPL-3.0`
- **Detected Stack**: Rust, Python (Spec: Python)
- **Top-level Directories**: `changelog.d`, `complement`, `contrib`, `debian`, `demo`, `docker`, `docs`, `rust`, `schema`, `scripts-dev`, `stubs`, `synapse`
- **Integration Strategy**: Optional Matrix homeserver in Collaboration profile
- **Backend Required**: Yes (Collaboration profile)
- **Known Limitations**: AGPL-3.0

### `element-x-ios`
- **Source**: https://github.com/element-hq/element-x-ios
- **Commit / Tag**: `44dc442` (`nightly/26.12.4.1389`)
- **License**: `AGPL-3.0`
- **Detected Stack**: Swift (Spec: Swift / SwiftUI)
- **Top-level Directories**: `AccessibilityTests`, `Components`, `ElementX`, `ElementX.xcodeproj`, `Enterprise`, `IntegrationTests`, `NSE`, `PreviewTests`, `ShareExtension`, `Tools`, `UITests`, `UnitTests`
- **Integration Strategy**: Architecture/Matrix SDK reference for native iOS
- **Backend Required**: Optional
- **Known Limitations**: Apache-2.0

### `nextcloud-spreed`
- **Source**: https://github.com/nextcloud/spreed
- **Commit / Tag**: `1ec3737` (`1ec3737`)
- **License**: `AGPL-3.0`
- **Detected Stack**: JS/TS, PHP, C/C++/Make (Spec: PHP / JS)
- **Top-level Directories**: `LICENSES`, `appinfo`, `composer`, `docs`, `img`, `l10n`, `lib`, `src`, `templates`, `tests`, `vendor-bin`
- **Integration Strategy**: Optional Nextcloud Talk API adapter
- **Backend Required**: Yes (Collaboration profile)
- **Known Limitations**: AGPL-3.0

### `rocketchat`
- **Source**: https://github.com/RocketChat/Rocket.Chat
- **Commit / Tag**: `10a1f0b4` (`10a1f0b4`)
- **License**: `MIT`
- **Detected Stack**: JS/TS (Spec: TypeScript / Meteor)
- **Top-level Directories**: `apps`, `development`, `docs`, `ee`, `packages`, `scripts`
- **Integration Strategy**: Reference / optional REST/DDP adapter
- **Backend Required**: Optional
- **Known Limitations**: MIT

### `project-nomad`
- **Source**: https://github.com/Crosstalk-Solutions/project-nomad
- **Commit / Tag**: `f0786a0` (`f0786a0`)
- **License**: `Apache-2.0`
- **Detected Stack**: JS/TS, Docker (Spec: Python / Shell / Web)
- **Top-level Directories**: `admin`, `collections`, `install`
- **Integration Strategy**: Offline knowledge package curation & ZIM/content sync
- **Backend Required**: Optional
- **Known Limitations**: Large bundles stored on backend or selectively downloaded

### `kiwix-tools`
- **Source**: https://github.com/kiwix/kiwix-tools
- **Commit / Tag**: `59968f5` (`59968f5`)
- **License**: `GPL-3.0`
- **Detected Stack**: Mixed/Custom (Spec: C++)
- **Top-level Directories**: `debian`, `docker`, `docs`, `src`
- **Integration Strategy**: Backend kiwix-serve ZIM host + mobile offline reader/downloader
- **Backend Required**: Optional (local MD/HTML/PDF offline; ZIM via backend or local parser)
- **Known Limitations**: GPL-3.0

### `kolibri`
- **Source**: https://github.com/learningequality/kolibri
- **Commit / Tag**: `ac5c20f` (`ac5c20f`)
- **License**: `MIT`
- **Detected Stack**: JS/TS, Python, C/C++/Make (Spec: Python / Vue)
- **Top-level Directories**: `build_tools`, `docker`, `docs`, `integration_testing`, `kolibri`, `packages`, `platforms`, `python_packages`, `requirements`, `scripts`, `test`
- **Integration Strategy**: Optional learning content server + mobile viewer
- **Backend Required**: Optional
- **Known Limitations**: MIT

### `snipe-it`
- **Source**: https://github.com/snipe/snipe-it
- **Commit / Tag**: `10b8df5` (`10b8df5`)
- **License**: `AGPL-3.0`
- **Detected Stack**: JS/TS, PHP, Docker (Spec: PHP / Laravel)
- **Top-level Directories**: `ansible`, `app`, `bootstrap`, `config`, `database`, `docker`, `public`, `resources`, `routes`, `sample_csvs`, `storage`, `stubs`
- **Integration Strategy**: Primary IT asset management API adapter + local asset DB
- **Backend Required**: Optional (local asset DB works offline)
- **Known Limitations**: AGPL-3.0

### `glpi`
- **Source**: https://github.com/glpi-project/glpi
- **Commit / Tag**: `cafa82f` (`cafa82f`)
- **License**: `GPL-3.0`
- **Detected Stack**: JS/TS, PHP, C/C++/Make (Spec: PHP)
- **Top-level Directories**: `ajax`, `bin`, `config`, `css`, `dependency_injection`, `files`, `front`, `inc`, `install`, `js`, `lib`, `locales`
- **Integration Strategy**: ITSM/CMDB reference & REST adapter
- **Backend Required**: Optional
- **Known Limitations**: GPL-2.0+

### `zammad`
- **Source**: https://github.com/zammad/zammad
- **Commit / Tag**: `74d7b4ca` (`74d7b4ca`)
- **License**: `AGPL-3.0`
- **Detected Stack**: JS/TS, Ruby, Docker (Spec: Ruby on Rails)
- **Top-level Directories**: `app`, `bin`, `config`, `contrib`, `db`, `doc`, `i18n`, `lib`, `log`, `public`, `script`, `spec`
- **Integration Strategy**: Helpdesk ticket API adapter + local ticket queue
- **Backend Required**: Optional
- **Known Limitations**: AGPL-3.0

### `freescout`
- **Source**: https://github.com/freescout/freescout
- **Commit / Tag**: `30dddf7` (`1.8.256`)
- **License**: `AGPL-3.0`
- **Detected Stack**: JS/TS, PHP (Spec: PHP / Laravel)
- **Top-level Directories**: `Modules`, `app`, `bootstrap`, `config`, `database`, `overrides`, `public`, `resources`, `routes`, `storage`, `tests`, `tools`
- **Integration Strategy**: Helpdesk reference / adapter
- **Backend Required**: Optional
- **Known Limitations**: AGPL-3.0

### `orangehrm`
- **Source**: https://github.com/orangehrm/orangehrm
- **Commit / Tag**: `230e9cf` (`v5.9.1`)
- **License**: `GPL-3.0`
- **Detected Stack**: Docker (Spec: PHP)
- **Top-level Directories**: `bin`, `build`, `devTools`, `installer`, `lib`, `src`, `web`
- **Integration Strategy**: HR directory reference / RBAC-gated adapter
- **Backend Required**: Optional
- **Known Limitations**: GPL-2.0

### `frappe-hrms`
- **Source**: https://github.com/frappe/hrms
- **Commit / Tag**: `c325eea` (`c325eea`)
- **License**: `GPL-3.0`
- **Detected Stack**: JS/TS, Python (Spec: Python / Frappe)
- **Top-level Directories**: `docker`, `frappe-ui`, `frontend`, `hrms`, `islands`, `roster`, `semgrep`, `studio`
- **Integration Strategy**: HR reference / adapter
- **Backend Required**: Optional
- **Known Limitations**: GPL-3.0

### `bookstack`
- **Source**: https://github.com/BookStackApp/BookStack
- **Commit / Tag**: `173fd86` (`173fd86`)
- **License**: `MIT`
- **Detected Stack**: JS/TS, PHP (Spec: PHP / Laravel)
- **Top-level Directories**: `app`, `bootstrap`, `database`, `dev`, `lang`, `public`, `resources`, `routes`, `storage`, `tests`, `themes`
- **Integration Strategy**: Documentation/Wiki API adapter + local Markdown editor
- **Backend Required**: Optional (local Markdown works offline)
- **Known Limitations**: MIT

### `wikijs`
- **Source**: https://github.com/requarks/wiki
- **Commit / Tag**: `b85bf3c` (`b85bf3c`)
- **License**: `AGPL-3.0`
- **Detected Stack**: Mixed/Custom (Spec: Node.js / TypeScript)
- **Top-level Directories**: `backend`, `blocks`, `dev`, `frontend`
- **Integration Strategy**: Wiki GraphQL API adapter
- **Backend Required**: Optional
- **Known Limitations**: AGPL-3.0

### `docmost`
- **Source**: https://github.com/docmost/docmost
- **Commit / Tag**: `f8602a2` (`f8602a2`)
- **License**: `AGPL-3.0`
- **Detected Stack**: JS/TS, Docker (Spec: TypeScript / NestJS)
- **Top-level Directories**: `apps`, `packages`, `patches`
- **Integration Strategy**: Collaborative docs reference / adapter
- **Backend Required**: Optional
- **Known Limitations**: AGPL-3.0

### `nextcloud-server`
- **Source**: https://github.com/nextcloud/server
- **Commit / Tag**: `4f0f867a` (`4f0f867a`)
- **License**: `AGPL-3.0`
- **Detected Stack**: JS/TS, PHP, C/C++/Make (Spec: PHP)
- **Top-level Directories**: `3rdparty`, `LICENSES`, `__mocks__`, `__tests__`, `apps`, `build`, `config`, `contribute`, `core`, `dist`, `lib`, `ocs`
- **Integration Strategy**: Optional WebDAV/OCS file & collaboration backend
- **Backend Required**: Yes (Productivity profile)
- **Known Limitations**: AGPL-3.0

### `appflowy`
- **Source**: https://github.com/AppFlowy-IO/AppFlowy
- **Commit / Tag**: `8fcee27` (`0.15.0`)
- **License**: `AGPL-3.0`
- **Detected Stack**: Mixed/Custom (Spec: Flutter / Rust)
- **Top-level Directories**: `doc`, `frontend`, `project.inlang`
- **Integration Strategy**: Data model reference only (Flutter prohibited)
- **Backend Required**: N/A
- **Known Limitations**: Flutter prohibited; native Swift/Kotlin docs module used

### `affine`
- **Source**: https://github.com/toeverything/AFFiNE
- **Commit / Tag**: `11e25dc` (`11e25dc`)
- **License**: `MIT`
- **Detected Stack**: Rust, JS/TS (Spec: TypeScript / Rust)
- **Top-level Directories**: `blocksuite`, `docs`, `packages`, `scripts`, `tests`, `tools`
- **Integration Strategy**: Block/canvas schema reference
- **Backend Required**: Optional
- **Known Limitations**: MIT

### `cryptomator`
- **Source**: https://github.com/cryptomator/cryptomator
- **Commit / Tag**: `c75e000` (`c75e000`)
- **License**: `GPL-3.0`
- **Detected Stack**: Mixed/Custom (Spec: Java)
- **Top-level Directories**: `dist`, `license`, `src`
- **Integration Strategy**: Native CryptoKit/JCA AES-256-GCM file encryption + vault metadata
- **Backend Required**: No (100% offline)
- **Known Limitations**: GPL-3.0; native mobile file crypto implemented without JavaFX

### `veracrypt`
- **Source**: https://github.com/veracrypt/VeraCrypt
- **Commit / Tag**: `39a1287` (`39a1287`)
- **License**: `Apache-2.0`
- **Detected Stack**: Mixed/Custom (Spec: C / C++)
- **Top-level Directories**: `Tests`, `Translations`, `contrib`, `doc`, `src`
- **Integration Strategy**: Format/limitations documented; desktop container mounting unsupported on mobile
- **Backend Required**: Backend/Desktop only for VeraCrypt volumes
- **Known Limitations**: iOS/Android sandboxes cannot mount block-device VeraCrypt volumes

### `gnupg`
- **Source**: https://github.com/gpg/gnupg
- **Commit / Tag**: `a17cd7e` (`a17cd7e`)
- **License**: `GPL-3.0`
- **Detected Stack**: Mixed/Custom (Spec: C)
- **Top-level Directories**: `agent`, `am`, `artwork`, `build-aux`, `common`, `dirmngr`, `doc`, `g10`, `g13`, `kbx`, `m4`, `po`
- **Integration Strategy**: OpenPGP key/sign/verify workflow reference & backend bridge
- **Backend Required**: Optional
- **Known Limitations**: GPL-3.0

### `age`
- **Source**: https://github.com/FiloSottile/age
- **Commit / Tag**: `27282b6` (`v1.4.0`)
- **License**: `BSD-3-Clause`
- **Detected Stack**: Go (Spec: Go)
- **Top-level Directories**: `agessh`, `armor`, `cmd`, `doc`, `extra`, `internal`, `logo`, `plugin`, `tag`, `testdata`
- **Integration Strategy**: Modern X25519/ChaCha20-Poly1305 file encryption format
- **Backend Required**: No (100% offline)
- **Known Limitations**: BSD-3-Clause; clean format for mobile file encryption

### `openssl`
- **Source**: https://github.com/openssl/openssl
- **Commit / Tag**: `9f08dad` (`9f08dad`)
- **License**: `Apache-2.0`
- **Detected Stack**: Mixed/Custom (Spec: C)
- **Top-level Directories**: `Configurations`, `VMS`, `apps`, `cloudflare-quiche`, `crypto`, `crypto-auditing`, `demos`, `dev`, `doc`, `exporters`, `external`, `fuzz`
- **Integration Strategy**: X.509/TLS certificate inspection reference (CryptoKit/Security/X509 on mobile)
- **Backend Required**: No
- **Known Limitations**: Apache-2.0

### `pi-hole`
- **Source**: https://github.com/pi-hole/pi-hole
- **Commit / Tag**: `f7c0220` (`v6.6`)
- **License**: `See LICENSE`
- **Detected Stack**: Mixed/Custom (Spec: Shell / C / PHP)
- **Top-level Directories**: `advanced`, `automated install`, `manpages`, `test`
- **Integration Strategy**: Docker DNS sinkhole + mobile DNS stats/blocklist API client
- **Backend Required**: Yes (Network/Privacy)
- **Known Limitations**: Requires Linux DNS host

### `headscale`
- **Source**: https://github.com/juanfont/headscale
- **Commit / Tag**: `b125085` (`b125085`)
- **License**: `BSD-3-Clause`
- **Detected Stack**: Go, C/C++/Make (Spec: Go)
- **Top-level Directories**: `client`, `cmd`, `cmdline`, `docs`, `gen`, `hscontrol`, `integration`, `nix`, `packaging`, `tools`
- **Integration Strategy**: Docker Tailscale-compatible control plane + mobile node status client
- **Backend Required**: Yes (Network/Privacy)
- **Known Limitations**: VPN tunnel uses platform NEPacketTunnelProvider / VpnService

### `rackline`
- **Source**: https://github.com/7assanyahya/rackline
- **Commit / Tag**: `3bd090e` (`3bd090e`)
- **License**: `MIT`
- **Detected Stack**: JS/TS (Spec: Inspecting)
- **Top-level Directories**: `docs`, `public`, `src`
- **Integration Strategy**: Direct data model & rack elevation integration
- **Backend Required**: Optional (local rack DB works offline)
- **Known Limitations**: See audit

### `it-tools`
- **Source**: https://github.com/CorentinTh/it-tools
- **Commit / Tag**: `d505845` (`d505845`)
- **License**: `GPL-3.0`
- **Detected Stack**: JS/TS, Docker (Spec: TypeScript / Vue)
- **Top-level Directories**: `_templates`, `locales`, `public`, `scripts`, `src`
- **Integration Strategy**: Ported natively to Swift & Kotlin offline utilities (100% local)
- **Backend Required**: No (100% offline)
- **Known Limitations**: MIT; all core tools ported natively without WebView

### `appwrite`
- **Source**: https://github.com/appwrite/appwrite
- **Commit / Tag**: `c218cbf0` (`c218cbf0`)
- **License**: `BSD-3-Clause`
- **Detected Stack**: Rust, JS/TS, PHP, Docker (Spec: PHP / Docker)
- **Top-level Directories**: `app`, `apps`, `bin`, `crates`, `dev`, `docker`, `docs`, `packages`, `public`, `rfc`, `src`, `tests`
- **Integration Strategy**: Evaluated; excluded from core to avoid duplicate auth/DB alongside Authentik + Gateway
- **Backend Required**: Optional / Excluded by default
- **Known Limitations**: Redundant with unified FastAPI/Go gateway + Authentik + PostgreSQL

### `drawio-desktop`
- **Source**: https://github.com/jgraph/drawio-desktop
- **Commit / Tag**: `d322c06` (`v32.8.8`)
- **License**: `GPL-3.0`
- **Detected Stack**: JS/TS (Spec: JavaScript / Electron)
- **Top-level Directories**: `build`, `doc`, `drawio`, `src`
- **Integration Strategy**: Native SwiftUI Canvas & Compose Canvas diagram studio with .drawio XML/SVG/PNG/PDF export
- **Backend Required**: No (100% offline)
- **Known Limitations**: Electron prohibited on mobile; native vector canvas implemented

### `mobsf`
- **Source**: https://github.com/MobSF/Mobile-Security-Framework-MobSF
- **Commit / Tag**: `3ac37e7` (`3ac37e7`)
- **License**: `GPL-3.0`
- **Detected Stack**: Python, Docker (Spec: Python / Django)
- **Top-level Directories**: `LICENSES`, `docker`, `mobsf`, `scripts`
- **Integration Strategy**: Docker MobSF REST APIv1 client + local static APK/IPA manifest/hash inspector
- **Backend Required**: Yes (for full MobSF dynamic/decompile)
- **Known Limitations**: Dynamic APK instrumentation requires Linux/Android emulator backend

### `dolphy-app`
- **Source**: https://github.com/unvoiddd/Dolphy-App
- **Commit / Tag**: `NOT_CLONED` (`N/A`)
- **License**: `N/A`
- **Detected Stack**: Inspecting (Spec: Inspecting)
- **Top-level Directories**: N/A
- **Integration Strategy**: Hardware Lab (NFC/BLE/Wi-Fi/QR) native Android + iOS CoreNFC/CoreBluetooth port
- **Backend Required**: No (100% offline)
- **Known Limitations**: iOS CoreNFC/CoreBluetooth restrictions apply vs Android

### `ollama`
- **Source**: https://github.com/ollama/ollama
- **Commit / Tag**: `8a71c43` (`v0.40.25`)
- **License**: `MIT`
- **Detected Stack**: Go, C/C++, Docker (Spec: Go / C++)
- **Top-level Directories**: `anthropic`, `api`, `apicompattest`, `app`, `auth`, `cmake`, `cmd`, `compatmigrate`, `create`, `decision`, `discover`, `docs`
- **Integration Strategy**: Docker AI profile REST client + mobile on-device fallback
- **Backend Required**: Yes (for server LLM inference)
- **Known Limitations**: Requires GPU/high-RAM host for large models

### `qdrant`
- **Source**: https://github.com/qdrant/qdrant
- **Commit / Tag**: `f3b7a4f` (`v1.20.4`)
- **License**: `Apache-2.0`
- **Detected Stack**: Rust, Docker (Spec: Rust)
- **Top-level Directories**: `config`, `docs`, `lib`, `openapi`, `pkg`, `src`, `tests`, `tools`
- **Integration Strategy**: Docker AI profile vector search/RAG backend
- **Backend Required**: Yes (for RAG semantic search)
- **Known Limitations**: Pairs with Ollama embeddings
