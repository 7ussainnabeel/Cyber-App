# Unified Platform Architecture

> **Phase 2 Deliverable** — System architecture, service boundaries, database isolation, offline-first sync, and threat model.

## 1. Architectural Principles

1. **Modular Monorepo with Service Boundaries**: Upstream applications (Wazuh, MobSF, Vaultwarden, 2FAuth, AFFiNE, Authentik, etc.) run behind clean container/API boundaries rather than being forced into a single monolithic database or rewritten unnecessarily.
2. **Offline-First Clients**: Flutter (iOS/Android), Web, and macOS clients persist operational data locally (SQLite/IndexedDB) and queue mutations in an outbox sync queue when offline.
3. **Strict Vault & Secret Isolation**:
   - `Vaultwarden` (passwords) and `2FAuth` (TOTP/HOTP) maintain their own isolated databases and encrypted storage volumes.
   - Vault secrets, OTP codes, and private keys are **never** logged, indexed into analytics, sent to AI context, or stored in the general platform database.
4. **Native Bridges for Hardware & OS APIs**:
   - `native/android`: Dolphy hardware/wireless lab, Host NFC reader/writer/HCE, BitChat BLE mesh.
   - `native/ios` & `native/macos`: Apple Intelligence (Foundation Models, App Intents, Vision, Core ML), CoreBluetooth (BitChat), CoreNFC (within Apple entitlements).
5. **Rebrandable Design System**: All branding (platform name, logos, colors, bilingual English/Arabic RTL strings) is driven by `core/configuration/branding.json` and consumed by Web, Flutter, and macOS apps.

## 2. Monorepo Layout

```text
unified-platform/
  apps/             # Client applications (web, mobile, macos)
  core/             # Shared domain, backend API gateway, auth/RBAC, sync, configuration, design-system
  native/           # Platform-native bridges (ios, android, macos)
  modules/          # Feature modules (cybersecurity, nfc-lab, rackline, api-studio, etc.)
  workers/          # Sandboxed/on-demand job runners (nmap, trivy, nuclei, gitleaks)
  integrations/     # Adapters for upstream services (wazuh, mobsf, 2fauth, proxmox, etc.)
  infrastructure/   # Docker Compose profiles, Raspberry Pi, Proxmox VM configs
  deployment/       # Deployment manifests, profiles, backup targets
  repositories/     # Pinned upstream clones (gitignored) and local forks
  scripts/          # Helper & maintenance scripts
  tests/            # Unit, integration, security, offline, and deployment tests
  docs/             # Architecture, audit reports, matrices, runbooks
  licenses/         # License inventory, upstream LICENSE copies, SBOM
  unified-platform.sh
```

## 3. Authentication & RBAC

- **Primary Identity Provider (IdP)**: OIDC/OAuth2 via Authentik (or Authelia on lightweight Raspberry Pi profiles) with MFA enforcement.
- **Role-Based Access Control (RBAC)**:
  - `super_admin`: Platform configuration, profile management, user/role administration (still restricted from reading other users' vault secrets).
  - `sec_analyst`: Cybersecurity dashboards, authorized scan execution, MobSF, Threat Intelligence, TheHive/Timesketch.
  - `it_admin`: Infrastructure, Proxmox, Rackline, Snipe-IT assets, Zammad/FreeScout support.
  - `developer`: API Studio, IT-Tools, Draw.io, Knowledge Center, AFFiNE workspaces.
  - `viewer` / `auditor`: Read-only dashboards and compliance reports.

## 4. Threat Model Summary

| Threat Surface | Mitigation |
| :--- | :--- |
| **Vault / OTP Leakage** | Separate DBs/volumes for Vaultwarden & 2FAuth; redaction filters on logs, telemetry, and AI prompts. |
| **Unauthorized Security Scans** | Target allowlists, explicit authorization checks, RBAC (`sec_analyst`+), and audit logging before running Nmap/ZAP/Nuclei. |
| **AI Command Execution** | No autonomous execution of destructive commands; human-in-the-loop review required. |
| **API Studio Scripts** | Sandboxed script execution with no host filesystem or internal metadata-service access. |
| **NFC Untrusted Payloads** | Strict NDEF/tag parsing with size limits and explicit user confirmation before acting on URIs/payloads. |
| **MobSF Uploaded Binaries** | Isolated analysis container, RBAC-gated report access, non-root execution. |
