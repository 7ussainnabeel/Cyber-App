# Testing & Quality Assurance

## 1. iOS (`apps/ios`)
- Command: `swift test --package-path apps/ios --disable-sandbox`
- Suites (`AegisPlatformTests`):
  - `testCryptoAESGCMRoundTrip` (PBKDF2 + AES-256-GCM)
  - `testRFC6238TOTPGenerationAndURI` (RFC 6238 SHA-1 vector `94287082` + `otpauth://` parser)
  - `testIsolatedVaultLifecycle` (Create, add, weak password detection, lock, wrong-password rejection, unlock)
  - `testSQLitePersistenceSearchAndSyncQueue` (SQLite upsert, global FTS-style search, sync queue ack, tombstone delete)
  - `testITToolsOfflineUtilities` (IPv4 CIDR, Base64, SHA-256)
  - `testAPIStudioCurlAndAssertions` (Quoted cURL tokenizer + declarative assertions)
  - `testDiagramStudioDrawioXMLExport` (`.drawio` mxGraphModel XML)
  - `testBitChatWireEncryptionRoundTrip` (ChaCha20-Poly1305 BLE payload)

## 2. Android (`apps/android`)
- Command: `gradle -p apps/android testDebugUnitTest assembleDebug`
- Suites (`AegisUnitTests`): AES-GCM, RFC 6238 TOTP, IsolatedVaultStore, IT-Tools IPv4/SHA-256, API Studio assertions.

## 3. Backend (`backend/gateway`)
- `test_gateway.py`: Health endpoint, device pairing, idempotent sync push/pull, device revocation, management action allowlist.
