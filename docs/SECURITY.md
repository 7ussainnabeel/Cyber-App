# Security Architecture

## 1. Core Security Principles
- **Encryption at Rest**:
  - iOS: Sensitive vault & TOTP seeds stored in Apple Keychain (`kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly` / biometric-gated `SecAccessControl`) and encrypted SQLite files protected by `NSFileProtectionComplete` + CryptoKit AES-GCM / ChaCha20-Poly1305.
  - Android: Keys wrapped in Android Keystore (hardware-backed TEE/StrongBox where available); EncryptedSharedPreferences / Tink / AES-256-GCM for sensitive payloads.
- **TLS in Transit**: Mandatory HTTPS/TLS 1.2+ for all backend communication. Certificate pinning/fingerprint verification supported in Connection Manager; TLS validation is never disabled.
- **Authentication & MFA**:
  - Local unlock via `LocalAuthentication` (Face ID / Touch ID / Passcode) on iOS and `BiometricPrompt` on Android.
  - Backend SSO via Authentik (OIDC PKCE) + device-bound ECDSA/Ed25519 keys.
- **Secrets Isolation**:
  - Password Vault database is physically separate from the general application database.
  - TOTP/HOTP secrets are isolated in Keychain/Keystore and excluded from general search indexes and AI prompt contexts.
- **Least Privilege & Sandboxing**:
  - API Studio test scripts execute in a strict declarative assertion sandbox (no shell execution).
  - Mobile apps never receive Docker socket access. Backend management goes through an authenticated, role-checked Management Agent with predefined allowlisted operations and audit logging.
  - Active security scans (Nmap, Nuclei, ZAP) require explicit target scope confirmation and authorization.
