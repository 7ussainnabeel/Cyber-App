# Feature Compatibility Matrix

| Module / Feature | Execution Category | iOS Status | Android Status | Backend Required | Notes |
|---|---|---|---|---|---|
| Main Dashboard & Global Search | Both Mobile | Implemented | Implemented | Optional | Live local counts + backend health when paired |
| IT-Tools (Hash, UUID, Base64, URL, JWT, IP/CIDR, JSON/YAML, Regex, QR, Crypto) | Both Mobile | Implemented | Implemented | No | 100% offline native Swift & Kotlin |
| API Studio (REST builder, headers/body, auth, response viewer, assertions, cURL) | Both Mobile | Implemented | Implemented | No | Sandboxed declarative assertions |
| Linux & Programming Knowledge Center | Both Mobile | Implemented | Implemented | No | Offline searchable reference with risk warnings |
| Documentation & Markdown Studio | Both Mobile | Implemented | Implemented | Optional | Local Markdown + BookStack/Nextcloud sync |
| Diagram Studio (.drawio XML, Canvas, Shapes, Connectors, Export) | Both Mobile | Implemented | Implemented | No | Native SwiftUI/Compose Canvas (no WebView) |
| Password Vault (Vaultwarden/KeePassXC model) | Local + Optional Backend | Implemented | Implemented | Optional | Isolated encrypted store; zero-knowledge |
| Authenticator (TOTP / HOTP / QR) | Local + Optional Backend | Implemented | Implemented | No | RFC 6238/4226 native; Keychain/Keystore |
| Project Management (Tasks, Kanban, Milestones) | Local + Optional Backend | Implemented | Implemented | Optional | Offline-first + OpenProject/Vikunja adapter |
| IT Operations (Assets, Helpdesk, Rackline) | Local + Optional Backend | Implemented | Implemented | Optional | Visual rack elevation + Snipe-IT/Zammad adapter |
| Cybersecurity Center (Findings, Triage, Scoped Scans) | Linux Backend + Mobile UI | Implemented (UI/Local) | Implemented (UI/Local) | Yes (for engines) | Wazuh, Suricata, Zeek, Nuclei, ZAP, Trivy, Greenbone, TheHive |
| MobSF Mobile Security | Linux Backend + Local Static | Implemented (UI/Hash) | Implemented (UI/Manifest) | Yes (for full/dynamic) | Dynamic APK instrumentation requires backend |
| Hardware Lab (NFC NDEF, BLE GATT, Wi-Fi, QR) | Native iOS / Android | Implemented | Implemented | No | CoreNFC/CoreBluetooth vs Android NFC/BLE |
| BitChat Offline BLE Mesh Messaging | Native iOS / Android | Implemented | Implemented | No | BLE discovery & encrypted local messaging |
| Offline Knowledge Library (ZIM/MD/HTML/PDF) | Local + Optional Backend | Implemented | Implemented | Optional | Storage-managed packages + Kiwix backend |
| Privacy & File Encryption (AES-GCM / ChaCha20) | Both Mobile | Implemented | Implemented | No | Native CryptoKit / JCA; VeraCrypt volumes backend-only |
| AI Assistant (Local + Ollama/Qdrant RAG) | Local + Optional Backend | Implemented | Implemented | Optional | NaturalLanguage on-device + Ollama/Qdrant |
| Pi-hole & Headscale Network Privacy | Linux Backend + Mobile UI | Implemented (UI) | Implemented (UI) | Yes | Managed via Backend profiles |
