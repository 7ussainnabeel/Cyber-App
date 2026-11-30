# Platform Compatibility Matrix

> **Phase 1 & 2 Deliverable** — Honest capability matrix across target platforms. Never claim a feature works on a platform where OS, hardware, or architecture constraints prevent it.

## Legend

- **Full**: Natively supported or full container/service support.
- **Client/API**: Controlled via unified UI/API; heavy execution runs on server/Proxmox/container.
- **Limited**: Partial support due to hardware, RAM, or OS sandbox restrictions.
- **Unsupported**: Not supported on this platform by OS/hardware design.

## Matrix

| Module / Capability | Web | iOS | Android | macOS | RPi 4B (8GB ARM64) | Proxmox VM (AMD64) | Notes |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **Core Platform UI & Backend** | Full | Full (Flutter) | Full (Flutter) | Full | Full | Full | Offline-first local SQLite/IndexedDB on clients |
| **Central IT Control Panel** | Full | Client/API | Client/API | Full | Full | Full | Manages profiles, health, jobs |
| **Wazuh / Suricata / Zeek** | Client/API | Client/API | Client/API | Client/API | Limited | Full | Heavy SIEM/IDS disabled by default on RPi 8GB |
| **Nmap / Nuclei / Trivy / Gitleaks** | Client/API | Client/API | Client/API | Full (CLI) | Full (ARM64) | Full | Authorized scans only; queued via workers |
| **Greenbone / OpenVAS / ZAP** | Client/API | Client/API | Client/API | Client/API | Unsupported (Default) | Full | High RAM/CPU; Proxmox profile recommended |
| **MobSF (Static Analysis)** | Client/API | Client/API | Client/API | Full | Limited | Full | Dynamic analysis requires dedicated emulator/VM |
| **Vaultwarden (Bitwarden)** | Full | Full | Full | Full | Full | Full | Isolated vault DB & container |
| **2FAuth** | Full | Full | Full | Full | Full | Full | Isolated authenticator DB & container |
| **Authentik (OIDC/MFA)** | Full | Client/API | Client/API | Client/API | Limited (RAM) | Full | Authelia available as lightweight RPi option |
| **NFC Lab (Reader/Writer)** | Unsupported | Limited (CoreNFC) | Full (Host NFC) | Unsupported | Unsupported | Unsupported | iOS restricted by CoreNFC entitlements & HCE limits |
| **Dolphy Hardware/Wireless Lab** | Unsupported | Unsupported | Full (Native) | Unsupported | Unsupported | Unsupported | Native Android hardware/radio integration only |
| **BitChat BLE Mesh** | Unsupported | Full (Native) | Full (Native) | Full (Native) | Unsupported | Unsupported | Native CoreBluetooth / Android BLE bridge |
| **Apple Intelligence** | Unsupported | Limited (Eligible) | Unsupported | Limited (Eligible) | Unsupported | Unsupported | Requires eligible Apple Silicon + OS version |
| **Local AI (Ollama + Qdrant)** | Client/API | Client/API | Client/API | Full (Apple Silicon) | Limited (Tiny models) | Full | Heavy LLMs require Proxmox / GPU / Apple Silicon |
| **IT-Tools** | Full | Full (Embedded) | Full (Embedded) | Full | Full | Full | Lightweight client-side utilities |
| **API Studio** | Full | Client/API | Client/API | Full | Full | Full | Script execution sandboxed |
| **draw.io Diagram Studio** | Full | Client/API | Client/API | Full | Full | Full | Offline-capable editor |
| **AFFiNE Collaboration** | Full | Client/API | Client/API | Full | Limited (RAM) | Full | Resource-assessed before enabling on RPi |
| **Project NOMAD** | Full | Offline Sync | Offline Sync | Full | Full | Full | Local/SSD storage recommended |
| **Rackline & Proxmox Mgmt** | Full | Client/API | Client/API | Full | Full | Full | Proxmox API integration; never auto-modify host |
