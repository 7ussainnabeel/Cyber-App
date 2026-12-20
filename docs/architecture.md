# Technical Architecture — Aegis Unified Platform

## 1. Overview
Aegis Unified Platform is a hybrid, offline-first IT, Cybersecurity, Infrastructure, Development, Knowledge, Communication, and Productivity platform consisting of:
1. **Native iOS Application** (`apps/ios/`): Swift 6, SwiftUI, Swift Concurrency, SQLite/CryptoKit/Keychain, Core NFC, Core Bluetooth, Network.framework, LocalAuthentication.
2. **Native Android Application** (`apps/android/`): Kotlin, Jetpack Compose (Material 3), Coroutines/Flow, Room/SQLCipher, Android Keystore, BiometricPrompt, CameraX, Android NFC & BLE APIs, WorkManager.
3. **Optional Self-Hosted Linux Backend** (`backend/`): Docker Compose with selectable profiles (`core`, `cybersecurity`, `network`, `productivity`, `collaboration`, `ai`, `complete`), fronted by a secure API Gateway + Management Agent.

## 2. Hybrid Execution Categories
Every module and feature is classified into one of six execution categories:
1. **Native iOS**: iOS-specific hardware/OS features (Core NFC NDEF, CoreBluetooth BitChat, LocalAuthentication FaceID/TouchID, Apple NaturalLanguage/FoundationModels).
2. **Native Android**: Android-specific hardware/OS features (Android NFC, BLE GATT, Wi-Fi diagnostics, local APK metadata inspection).
3. **Both Mobile Platforms**: 100% offline-capable modules (IT-Tools, API Studio, Knowledge Center, Linux & Programming Reference, Documentation/Markdown, Diagram Studio, Authenticator TOTP/HOTP, Local Password Vault, Local Project Management, Local Asset/Rack DB, File Encryption).
4. **Linux Docker Backend**: Server-heavy engines (Wazuh, Suricata, Zeek, Greenbone, Nuclei, ZAP, Trivy, Velociraptor, TheHive, Timesketch, MobSF dynamic/full, Authentik, OpenProject, Nextcloud, Mattermost/Synapse, Ollama, Qdrant, Pi-hole, Headscale).
5. **Local Mobile + Optional Backend**: Modules that work standalone offline and enrich/sync when paired with the backend (Vaultwarden sync, 2FAuth sync, OpenProject/Vikunja sync, Snipe-IT/Zammad sync, Rackline/Proxmox, AI Assistant with Ollama/Qdrant, Kiwix ZIM packages).
6. **Unsupported on Mobile**: Explicitly blocked/documented platform limits (VeraCrypt block-device mounting, raw SYN/promiscuous packet capture on unrooted iOS/Android, dynamic APK instrumentation on iOS, arbitrary NFC UID/payment-card emulation).

## 3. Monorepo Layout
- `apps/ios/` — Native SwiftUI app + Swift Package Manager (`Package.swift`) + Xcode project.
- `apps/android/` — Native Jetpack Compose app + Gradle Kotlin DSL.
- `shared/` — Logical data contracts (`entities.json`), sync protocol, security protocol.
- `modules/` — Module specifications and adapters mapping upstream repos to native/backend boundaries.
- `backend/` — Docker Compose profiles, FastAPI Gateway, Management Agent, deployment scripts.
- `repositories/` — `upstream/` (shallow-cloned upstream sources) and `manifest.csv`.
- `licenses/` — Preserved upstream license files and attribution inventory.
- `docs/` — Living architecture, audit, security, threat model, testing, and status documentation.
