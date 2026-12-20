# iOS Application Build & Architecture Guide

## Technology Stack
- **Language / UI**: Swift 6, SwiftUI, Swift Concurrency (`@MainActor`, `async/await`).
- **Package Manager**: Swift Package Manager (`apps/ios/Package.swift`).
- **Persistence**: Native `SQLite3` (`AegisPersistence/LocalDatabase.swift`) + isolated AES-256-GCM Password Vault (`AegisSecurity/VaultService.swift`) + Apple Keychain.
- **Hardware**: `CoreBluetooth` (`BitChatBLEManager`), `CoreNFC` (`NFCLabManager`).
- **Security**: `CryptoKit` (AES-GCM, ChaCha20-Poly1305, SHA-256/512, HMAC), `LocalAuthentication` (Face ID / Touch ID).

## Building & Testing
Run unit tests from the repository root:
```bash
swift test --package-path apps/ios --disable-sandbox
```
To open in Xcode for iOS Simulator / Device / TestFlight:
1. Open `apps/ios/Package.swift` in Xcode 16+ (or create an iOS App target using `apps/ios/App/AegisApp.swift` and `apps/ios/App/Info.plist`).
2. Configure your Apple Developer Team & Bundle Identifier (`com.aegis.platform`) in **Signing & Capabilities**.
3. Enable **Near Field Communication Tag Reading** capability for CoreNFC on physical iPhones.
4. Archive via **Product > Archive** for TestFlight distribution. Never commit `.p12` or provisioning profiles.
