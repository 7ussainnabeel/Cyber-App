# Aegis Unified Platform

A unified, offline-first **IT, Cybersecurity, Infrastructure, Development, Knowledge, Communication & Productivity** platform built with:
- **Native iOS App** (`apps/ios/`): Swift 6, SwiftUI, Swift Concurrency, SQLite, CryptoKit, Keychain, CoreBluetooth, CoreNFC.
- **Native Android App** (`apps/android/`): Kotlin, Jetpack Compose (Material 3), Coroutines/Flow, SQLite, JCA AES-GCM, OkHttp, Android NFC & BLE.
- **Optional Self-Hosted Linux Backend** (`backend/`): Docker Compose with selectable profiles (`core`, `cybersecurity`, `network`, `productivity`, `collaboration`, `ai`, `complete`) + FastAPI Gateway.

## Repository Structure
- `apps/ios/` — Native iOS SwiftPM package & SwiftUI app
- `apps/android/` — Native Android Gradle Kotlin/Compose app
- `shared/` — Logical data contracts (`entities.json`) & sync protocol
- `backend/` — `docker-compose.yml`, FastAPI gateway, `.env.example`, and lifecycle scripts
- `repositories/` — `manifest.csv` & `upstream/` clone script (`scripts/clone_upstream.sh`)
- `licenses/` — Preserved upstream license files
- `docs/` — Architecture, Repository Audit, Security, Threat Model, Feature Matrix, Testing, and Known Limitations

## Quick Verification
- **iOS Tests**: `swift test --package-path apps/ios --disable-sandbox`
- **Android Build & Tests**: `gradle -p apps/android testDebugUnitTest assembleDebug`
- **Backend**: `cd backend && ./scripts/install.sh && ./scripts/configure.sh && ./scripts/start.sh core`
