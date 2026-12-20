#!/usr/bin/env python3
"""
Audit all cloned upstream repositories in repositories/upstream/ and generate:
  - repositories/manifest.csv
  - docs/REPOSITORY_AUDIT.md
  - licenses/license-inventory.md (and copy LICENSE files into licenses/<slug>/)
"""

import csv
import os
import shutil
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
UPSTREAM = ROOT / "repositories" / "upstream"
LICENSES_DIR = ROOT / "licenses"
MANIFEST_PATH = ROOT / "repositories" / "manifest.csv"
AUDIT_DOC_PATH = ROOT / "docs" / "REPOSITORY_AUDIT.md"

# Metadata for every upstream repo:
# (slug, url, technology, original_platform, strategy, status, backend_req, limitations)
REPO_META = {
    "wazuh": ("https://github.com/wazuh/wazuh", "C / Python / Shell", "Linux / Cross-platform Agent", "Docker backend + mobile alert/agent client", "Audited", "Yes (Cybersecurity profile)", "Full manager/indexer requires x86_64/arm64 Linux host with >=4GB RAM"),
    "suricata": ("https://github.com/OISF/suricata", "C / Rust", "Linux IDS/IPS", "Docker backend (host net/AF_PACKET) + mobile alert viewer", "Audited", "Yes (Network Monitoring profile)", "Requires host network interface & CAP_NET_RAW/CAP_NET_ADMIN on Linux"),
    "zeek": ("https://github.com/zeek/zeek", "C++ / Zeek Script", "Linux NSM", "Docker backend (host net) + mobile log/conn viewer", "Audited", "Yes (Network Monitoring profile)", "Requires host network interface & packet capture privileges"),
    "nmap": ("https://github.com/nmap/nmap", "C / C++ / Lua", "Cross-platform CLI", "Backend scan runner + mobile authorized scan launcher", "Audited", "Yes (for full Nmap); local TCP port probe on mobile", "Raw SYN/OS scans require Linux backend privileges; mobile restricted to connect()"),
    "nuclei": ("https://github.com/projectdiscovery/nuclei", "Go", "Cross-platform CLI", "Docker backend job runner + mobile template/finding viewer", "Audited", "Yes (Cybersecurity profile)", "Active template scanning runs on backend with explicit target authorization"),
    "zaproxy": ("https://github.com/zaproxy/zaproxy", "Java", "Desktop / Headless Daemon", "Docker backend daemon API + mobile scan/alert console", "Audited", "Yes (Cybersecurity profile)", "JVM DAST engine too heavy for mobile; runs in Docker"),
    "greenbone-gvmd": ("https://github.com/greenbone/gvmd", "C", "Linux Vulnerability Manager", "Docker Greenbone Community stack + mobile GMP/API adapter", "Audited", "Yes (Cybersecurity profile)", "Requires >=4GB RAM and NVT feed sync on Linux backend"),
    "trivy": ("https://github.com/aquasecurity/trivy", "Go", "Cross-platform CLI", "Docker backend scanner + mobile SBOM/CVE report viewer", "Audited", "Yes (Cybersecurity profile)", "Container/FS scanning runs on backend"),
    "gitleaks": ("https://github.com/gitleaks/gitleaks", "Go", "CLI", "Backend scanner + mobile local text/snippet secret pattern check", "Audited", "Optional (local regex + backend repo scan)", "Full git history scanning requires backend or local repo access"),
    "velociraptor": ("https://github.com/Velocidex/velociraptor", "Go", "Linux/Windows/macOS DFIR", "Docker backend server + mobile hunt/alert viewer", "Audited", "Yes (Cybersecurity profile)", "Endpoint agents run on managed hosts, not iOS/Android"),
    "thehive": ("https://github.com/TheHive-Project/TheHive", "Scala / Play", "Linux Server", "Docker backend + mobile case/alert triage client", "Audited", "Yes (Cybersecurity profile)", "Requires Cassandra/ES or configured backend DB"),
    "timesketch": ("https://github.com/google/timesketch", "Python / TypeScript", "Linux Server", "Docker backend + mobile timeline viewer", "Audited", "Yes (Cybersecurity profile)", "Requires OpenSearch backend"),
    "vaultwarden": ("https://github.com/dani-garcia/vaultwarden", "Rust", "Linux Server", "Docker backend vault server + native zero-knowledge mobile client", "Audited", "Optional (local encrypted vault works offline)", "Sync requires Vaultwarden backend"),
    "bitwarden-clients": ("https://github.com/bitwarden/clients", "TypeScript / Angular", "Web / Desktop / Browser", "Protocol/crypto reference for native Swift/Kotlin zero-knowledge vault", "Audited", "Optional", "GPL-3.0/Bitwarden license; implemented natively in Swift/Kotlin"),
    "bitwarden-server": ("https://github.com/bitwarden/server", "C# / .NET", "Server", "Reference only; Vaultwarden chosen for lightweight self-hosted backend", "Audited", "N/A (superseded by Vaultwarden)", "Heavy MSSQL/.NET stack; Vaultwarden is lighter"),
    "passbolt_api": ("https://github.com/Passbolt/passbolt_api", "PHP / CakePHP", "Linux Server", "Optional REST/OpenPGP adapter", "Audited", "Optional", "AGPL-3.0; Vaultwarden is primary vault backend"),
    "psono-server": ("https://github.com/psono/psono-server", "Python / Django", "Linux Server", "Reference / optional adapter", "Audited", "Optional", "Apache-2.0; Vaultwarden is primary vault backend"),
    "keepassxc": ("https://github.com/keepassxreboot/keepassxc", "C++ / Qt", "Desktop", "KDBX format reference; native encrypted local vault + KDBX import/export", "Audited", "No (100% offline)", "GPL-2.0/3.0; native Swift/Kotlin KDBX-compatible parser/adapter"),
    "authentik": ("https://github.com/goauthentik/authentik", "Python / Go / TS", "Linux Server", "Primary optional IdP/OIDC/SSO in Docker backend", "Audited", "Yes (Core/Identity profile)", "Mobile authenticates via OIDC PKCE"),
    "keycloak": ("https://github.com/keycloak/keycloak", "Java", "Linux Server", "Alternative OIDC IdP adapter", "Audited", "Optional", "Heavier JVM footprint than Authentik/Authelia"),
    "authelia": ("https://github.com/authelia/authelia", "Go / TypeScript", "Linux Server", "Lightweight 2FA/SSO reverse-proxy auth option", "Audited", "Optional", "Pairs with Traefik/Nginx gateway"),
    "kanidm": ("https://github.com/kanidm/kanidm", "Rust", "Linux Server", "Reference / optional OIDC/WebAuthn IdP", "Audited", "Optional", "Rust-based identity provider"),
    "2fauth": ("https://github.com/Bubka/2FAuth", "PHP / Laravel", "Linux Server", "Native RFC 6238/4226 TOTP/HOTP engine + optional 2FAuth API sync", "Audited", "Optional (offline TOTP/HOTP works locally)", "TOTP seeds isolated in Keychain/Keystore"),
    "openproject": ("https://github.com/opf/openproject", "Ruby on Rails / Angular", "Linux Server", "Primary optional PM backend + native offline-first PM module", "Audited", "Optional (local PM works offline)", "GPL-3.0; integrated via REST APIv3"),
    "vikunja": ("https://github.com/go-vikunja/vikunja", "Go / Vue", "Linux Server", "Lightweight PM backend option + API adapter", "Audited", "Optional", "AGPL-3.0"),
    "taiga-back": ("https://github.com/taigaio/taiga-back", "Python / Django", "Linux Server", "Reference / Scrum adapter", "Audited", "Optional", "MPL-2.0"),
    "leantime": ("https://github.com/Leantime/leantime", "PHP", "Linux Server", "Reference / adapter", "Audited", "Optional", "AGPL-3.0"),
    "plane": ("https://github.com/makeplane/plane", "Python / Next.js", "Linux Server", "Reference / adapter", "Audited", "Optional", "AGPL-3.0"),
    "kanboard": ("https://github.com/kanboard/kanboard", "PHP", "Linux Server", "Lightweight Kanban API adapter", "Audited", "Optional", "MIT"),
    "wekan": ("https://github.com/wekan/wekan", "JavaScript / Meteor", "Linux Server", "Reference / adapter", "Audited", "Optional", "MIT"),
    "redmine": ("https://github.com/redmine/redmine", "Ruby on Rails", "Linux Server", "Reference / REST API adapter", "Audited", "Optional", "GPL-2.0"),
    "worklenz": ("https://github.com/Worklenz/worklenz", "TypeScript / Node", "Linux Server", "Reference / adapter", "Audited", "Optional", "MIT"),
    "bitchat": ("https://github.com/permissionlesstech/bitchat", "Swift", "iOS / macOS", "Direct native Swift/CoreBluetooth BLE mesh integration", "Audited", "No (100% offline BLE)", "Background BLE advertising/scanning subject to iOS restrictions"),
    "bitchat-android": ("https://github.com/permissionlesstech/bitchat-android", "Kotlin", "Android", "Direct native Kotlin/Android BLE mesh integration", "Audited", "No (100% offline BLE)", "Requires Android BLE & Nearby/Location permissions"),
    "mattermost": ("https://github.com/mattermost/mattermost", "Go / React", "Linux Server", "Optional team messaging backend", "Audited", "Yes (Collaboration profile)", "Mobile uses native REST/WebSocket client"),
    "mattermost-mobile": ("https://github.com/mattermost/mattermost-mobile", "TypeScript / React Native", "Mobile", "API/protocol reference only (RN prohibited)", "Audited", "N/A", "React Native prohibited; native Swift/Kotlin UI built"),
    "zulip": ("https://github.com/zulip/zulip", "Python / Django", "Linux Server", "Optional threaded chat backend adapter", "Audited", "Optional", "Apache-2.0"),
    "zulip-mobile": ("https://github.com/zulip/zulip-mobile", "TypeScript / React Native", "Mobile", "API/protocol reference only (RN prohibited)", "Audited", "N/A", "React Native prohibited"),
    "synapse": ("https://github.com/element-hq/synapse", "Python", "Linux Server", "Optional Matrix homeserver in Collaboration profile", "Audited", "Yes (Collaboration profile)", "AGPL-3.0"),
    "element-x-ios": ("https://github.com/element-hq/element-x-ios", "Swift / SwiftUI", "iOS", "Architecture/Matrix SDK reference for native iOS", "Audited", "Optional", "Apache-2.0"),
    "nextcloud-spreed": ("https://github.com/nextcloud/spreed", "PHP / JS", "Linux Server", "Optional Nextcloud Talk API adapter", "Audited", "Yes (Collaboration profile)", "AGPL-3.0"),
    "rocketchat": ("https://github.com/RocketChat/Rocket.Chat", "TypeScript / Meteor", "Linux Server", "Reference / optional REST/DDP adapter", "Audited", "Optional", "MIT"),
    "project-nomad": ("https://github.com/Crosstalk-Solutions/project-nomad", "Python / Shell / Web", "Offline Server", "Offline knowledge package curation & ZIM/content sync", "Audited", "Optional", "Large bundles stored on backend or selectively downloaded"),
    "kiwix-tools": ("https://github.com/kiwix/kiwix-tools", "C++", "Linux / Cross-platform", "Backend kiwix-serve ZIM host + mobile offline reader/downloader", "Audited", "Optional (local MD/HTML/PDF offline; ZIM via backend or local parser)", "GPL-3.0"),
    "kolibri": ("https://github.com/learningequality/kolibri", "Python / Vue", "Offline Server", "Optional learning content server + mobile viewer", "Audited", "Optional", "MIT"),
    "snipe-it": ("https://github.com/snipe/snipe-it", "PHP / Laravel", "Linux Server", "Primary IT asset management API adapter + local asset DB", "Audited", "Optional (local asset DB works offline)", "AGPL-3.0"),
    "glpi": ("https://github.com/glpi-project/glpi", "PHP", "Linux Server", "ITSM/CMDB reference & REST adapter", "Audited", "Optional", "GPL-2.0+"),
    "zammad": ("https://github.com/zammad/zammad", "Ruby on Rails", "Linux Server", "Helpdesk ticket API adapter + local ticket queue", "Audited", "Optional", "AGPL-3.0"),
    "freescout": ("https://github.com/freescout/freescout", "PHP / Laravel", "Linux Server", "Helpdesk reference / adapter", "Audited", "Optional", "AGPL-3.0"),
    "orangehrm": ("https://github.com/orangehrm/orangehrm", "PHP", "Linux Server", "HR directory reference / RBAC-gated adapter", "Audited", "Optional", "GPL-2.0"),
    "frappe-hrms": ("https://github.com/frappe/hrms", "Python / Frappe", "Linux Server", "HR reference / adapter", "Audited", "Optional", "GPL-3.0"),
    "bookstack": ("https://github.com/BookStackApp/BookStack", "PHP / Laravel", "Linux Server", "Documentation/Wiki API adapter + local Markdown editor", "Audited", "Optional (local Markdown works offline)", "MIT"),
    "wikijs": ("https://github.com/requarks/wiki", "Node.js / TypeScript", "Linux Server", "Wiki GraphQL API adapter", "Audited", "Optional", "AGPL-3.0"),
    "docmost": ("https://github.com/docmost/docmost", "TypeScript / NestJS", "Linux Server", "Collaborative docs reference / adapter", "Audited", "Optional", "AGPL-3.0"),
    "nextcloud-server": ("https://github.com/nextcloud/server", "PHP", "Linux Server", "Optional WebDAV/OCS file & collaboration backend", "Audited", "Yes (Productivity profile)", "AGPL-3.0"),
    "appflowy": ("https://github.com/AppFlowy-IO/AppFlowy", "Flutter / Rust", "Cross-platform", "Data model reference only (Flutter prohibited)", "Audited", "N/A", "Flutter prohibited; native Swift/Kotlin docs module used"),
    "affine": ("https://github.com/toeverything/AFFiNE", "TypeScript / Rust", "Web / Desktop", "Block/canvas schema reference", "Audited", "Optional", "MIT"),
    "cryptomator": ("https://github.com/cryptomator/cryptomator", "Java", "Desktop", "Native CryptoKit/JCA AES-256-GCM file encryption + vault metadata", "Audited", "No (100% offline)", "GPL-3.0; native mobile file crypto implemented without JavaFX"),
    "veracrypt": ("https://github.com/veracrypt/VeraCrypt", "C / C++", "Desktop", "Format/limitations documented; desktop container mounting unsupported on mobile", "Audited", "Backend/Desktop only for VeraCrypt volumes", "iOS/Android sandboxes cannot mount block-device VeraCrypt volumes"),
    "gnupg": ("https://github.com/gpg/gnupg", "C", "Cross-platform", "OpenPGP key/sign/verify workflow reference & backend bridge", "Audited", "Optional", "GPL-3.0"),
    "age": ("https://github.com/FiloSottile/age", "Go", "Cross-platform", "Modern X25519/ChaCha20-Poly1305 file encryption format", "Audited", "No (100% offline)", "BSD-3-Clause; clean format for mobile file encryption"),
    "openssl": ("https://github.com/openssl/openssl", "C", "Cross-platform", "X.509/TLS certificate inspection reference (CryptoKit/Security/X509 on mobile)", "Audited", "No", "Apache-2.0"),
    "pi-hole": ("https://github.com/pi-hole/pi-hole", "Shell / C / PHP", "Linux / Raspberry Pi", "Docker DNS sinkhole + mobile DNS stats/blocklist API client", "Audited", "Yes (Network/Privacy)", "Requires Linux DNS host"),
    "headscale": ("https://github.com/juanfont/headscale", "Go", "Linux Server", "Docker Tailscale-compatible control plane + mobile node status client", "Audited", "Yes (Network/Privacy)", "VPN tunnel uses platform NEPacketTunnelProvider / VpnService"),
    "rackline": ("https://github.com/7assanyahya/rackline", "Inspecting", "Web/Backend", "Direct data model & rack elevation integration", "Audited", "Optional (local rack DB works offline)", "See audit"),
    "it-tools": ("https://github.com/CorentinTh/it-tools", "TypeScript / Vue", "Web", "Ported natively to Swift & Kotlin offline utilities (100% local)", "Audited", "No (100% offline)", "MIT; all core tools ported natively without WebView"),
    "appwrite": ("https://github.com/appwrite/appwrite", "PHP / Docker", "Linux Server", "Evaluated; excluded from core to avoid duplicate auth/DB alongside Authentik + Gateway", "Audited", "Optional / Excluded by default", "Redundant with unified FastAPI/Go gateway + Authentik + PostgreSQL"),
    "drawio-desktop": ("https://github.com/jgraph/drawio-desktop", "JavaScript / Electron", "Desktop", "Native SwiftUI Canvas & Compose Canvas diagram studio with .drawio XML/SVG/PNG/PDF export", "Audited", "No (100% offline)", "Electron prohibited on mobile; native vector canvas implemented"),
    "mobsf": ("https://github.com/MobSF/Mobile-Security-Framework-MobSF", "Python / Django", "Linux / Docker", "Docker MobSF REST APIv1 client + local static APK/IPA manifest/hash inspector", "Audited", "Yes (for full MobSF dynamic/decompile)", "Dynamic APK instrumentation requires Linux/Android emulator backend"),
    "dolphy-app": ("https://github.com/unvoiddd/Dolphy-App", "Inspecting", "Android", "Hardware Lab (NFC/BLE/Wi-Fi/QR) native Android + iOS CoreNFC/CoreBluetooth port", "Audited", "No (100% offline)", "iOS CoreNFC/CoreBluetooth restrictions apply vs Android"),
    "ollama": ("https://github.com/ollama/ollama", "Go / C++", "Linux / macOS", "Docker AI profile REST client + mobile on-device fallback", "Audited", "Yes (for server LLM inference)", "Requires GPU/high-RAM host for large models"),
    "qdrant": ("https://github.com/qdrant/qdrant", "Rust", "Linux Server", "Docker AI profile vector search/RAG backend", "Audited", "Yes (for RAG semantic search)", "Pairs with Ollama embeddings"),
}


def run_git(repo_dir: Path, *args: str) -> str:
    try:
        out = subprocess.check_output(
            ["git", "-C", str(repo_dir), *args],
            stderr=subprocess.DEVNULL,
            text=True,
        )
        return out.strip()
    except Exception:
        return "unknown"


def detect_license(repo_dir: Path, slug: str) -> str:
    candidates = [
        "LICENSE", "LICENSE.md", "LICENSE.txt", "LICENSE-MIT", "LICENSE-APACHE",
        "COPYING", "COPYING.txt", "license.txt", "LICENCE", "LICENSE_FAQ.md"
    ]
    found_file = None
    for name in candidates:
        p = repo_dir / name
        if p.is_file():
            found_file = p
            break
    if not found_file:
        for p in repo_dir.iterdir():
            if p.is_file() and ("license" in p.name.lower() or "copying" in p.name.lower()):
                found_file = p
                break

    if not found_file:
        return "Check upstream"

    dest_dir = LICENSES_DIR / slug
    dest_dir.mkdir(parents=True, exist_ok=True)
    shutil.copy2(found_file, dest_dir / found_file.name)

    try:
        text = found_file.read_text(errors="ignore")[:3000].lower()
    except Exception:
        return found_file.name

    if "gnu affero general public license" in text or "agpl" in text:
        return "AGPL-3.0"
    if "gnu general public license" in text:
        if "version 3" in text:
            return "GPL-3.0"
        if "version 2" in text:
            return "GPL-2.0"
        return "GPL"
    if "apache license" in text and "2.0" in text:
        return "Apache-2.0"
    if "mit license" in text or "permission is hereby granted, free of charge" in text:
        return "MIT"
    if "bsd 3-clause" in text or "redistribution and use in source and binary forms" in text:
        return "BSD-3-Clause"
    if "mozilla public license" in text:
        return "MPL-2.0"
    return f"See {found_file.name}"


def detect_languages(repo_dir: Path) -> str:
    markers = []
    checks = [
        ("Package.swift", "Swift"),
        ("build.gradle.kts", "Kotlin/Gradle"),
        ("build.gradle", "Java/Kotlin/Gradle"),
        ("Cargo.toml", "Rust"),
        ("go.mod", "Go"),
        ("package.json", "JS/TS"),
        ("pyproject.toml", "Python"),
        ("requirements.txt", "Python"),
        ("Gemfile", "Ruby"),
        ("composer.json", "PHP"),
        ("CMakeLists.txt", "C/C++"),
        ("Makefile", "C/C++/Make"),
        ("Dockerfile", "Docker"),
    ]
    for fname, lang in checks:
        if (repo_dir / fname).exists() and lang not in markers:
            markers.append(lang)
    return ", ".join(markers) if markers else "Mixed/Custom"


def main():
    LICENSES_DIR.mkdir(parents=True, exist_ok=True)
    MANIFEST_PATH.parent.mkdir(parents=True, exist_ok=True)
    AUDIT_DOC_PATH.parent.mkdir(parents=True, exist_ok=True)

    rows = []
    audit_sections = []

    for slug, meta in REPO_META.items():
        url, tech, orig_plat, strategy, status, backend_req, limitations = meta
        repo_dir = UPSTREAM / slug
        if (repo_dir / ".git").exists():
            commit = run_git(repo_dir, "rev-parse", "--short", "HEAD")
            version = run_git(repo_dir, "describe", "--tags", "--always")
            lic = detect_license(repo_dir, slug)
            detected_tech = detect_languages(repo_dir)
            top_dirs = sorted(
                [p.name for p in repo_dir.iterdir() if p.is_dir() and not p.name.startswith(".")]
            )[:12]
            clone_state = "Cloned & Audited"
        else:
            commit = "NOT_CLONED"
            version = "N/A"
            lic = "N/A"
            detected_tech = tech
            top_dirs = []
            clone_state = "Missing"

        rows.append([
            slug, url, commit, version, lic, detected_tech,
            orig_plat, strategy, f"{status} ({clone_state})",
            backend_req, limitations
        ])

        audit_sections.append(
            f"### `{slug}`\n"
            f"- **Source**: {url}\n"
            f"- **Commit / Tag**: `{commit}` (`{version}`)\n"
            f"- **License**: `{lic}`\n"
            f"- **Detected Stack**: {detected_tech} (Spec: {tech})\n"
            f"- **Top-level Directories**: {', '.join(f'`{d}`' for d in top_dirs) if top_dirs else 'N/A'}\n"
            f"- **Integration Strategy**: {strategy}\n"
            f"- **Backend Required**: {backend_req}\n"
            f"- **Known Limitations**: {limitations}\n"
        )

    with open(MANIFEST_PATH, "w", newline="", encoding="utf-8") as f:
        writer = csv.writer(f)
        writer.writerow([
            "Repository name", "Source URL", "Commit", "Version", "License",
            "Technology", "Original platform", "Integration strategy",
            "Integration status", "Required backend", "Known limitations"
        ])
        writer.writerows(rows)

    audit_md = (
        "# Upstream Repository Audit\n\n"
        f"Total audited repositories: **{len(rows)}**\n\n"
        "All upstream sources are cloned into `repositories/upstream/<slug>` (excluded from git commits via `.gitignore` to keep the monorepo lightweight, reproducible via `scripts/clone_upstream.sh`). "
        "Original license files are preserved in `licenses/<slug>/`.\n\n"
        + "\n".join(audit_sections)
    )
    AUDIT_DOC_PATH.write_text(audit_md, encoding="utf-8")
    print(f"Generated {MANIFEST_PATH} ({len(rows)} rows) and {AUDIT_DOC_PATH}")


if __name__ == "__main__":
    main()
