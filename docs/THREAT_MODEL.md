# Threat Model & Trust Boundaries

## 1. Trust Boundaries
1. **iOS Local Storage Boundary**: App sandbox container + Keychain + Data Protection classes.
2. **Android Local Storage Boundary**: App private internal storage (`/data/data/...`) + Android Keystore.
3. **Mobile Application Process Boundary**: Untrusted inputs (QR codes, NDEF tags, BLE packets from BitChat peers, imported `.drawio`/`.json`/`.kdbx` files, API responses) must be validated and size-bounded before parsing.
4. **Backend API Gateway Boundary**: Terminates TLS, enforces OIDC/JWT + device-revocation checks, rate limiting, and input validation.
5. **Docker Services Boundary**: Isolated Docker bridge networks (`core_net`, `sec_net`, `ai_net`); only the reverse proxy/gateway exposes ports externally.
6. **Service-Owned Databases Boundary**: PostgreSQL/OpenSearch/Redis instances are internal-only (no host port exposure by default).
7. **External Network Integrations Boundary**: Network monitoring (Suricata/Zeek) requires explicit host interface configuration and `CAP_NET_RAW`/`CAP_NET_ADMIN`; isolated from general app data.

## 2. Key Threats & Mitigations
| Threat | Mitigation |
|---|---|
| Stolen/lost mobile device | Biometric/passcode lock, hardware-backed Keychain/Keystore, remote device revocation on backend |
| Vault or TOTP leakage via AI/Search | Physical DB isolation; vault & TOTP tables excluded from FTS index and AI context builder |
| Malicious BLE/NFC payload | Strict length/type validation on NDEF & BitChat frames; user confirmation before NFC write |
| Unauthorized active scanning | Target scope allowlist + explicit confirmation modal + audit log entry |
| Docker socket compromise | Docker socket never exposed to mobile; Management Agent exposes only allowlisted health/profile actions |
| Arbitrary code execution in API Studio | Declarative JSONPath/status/latency assertions only; no `eval` or shell execution |
