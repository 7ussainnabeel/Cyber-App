# Offline-First Synchronization & Pairing Protocol

## 1. Design Principles
- **Offline-first**: Every local write commits immediately to the encrypted local database (GRDB/SQLite on iOS, Room/SQLite on Android) and appends an idempotent `SyncEvent` to the local `sync_queue`.
- **No silent overwrites**: Version vectors (`version`, `updatedAt`, `deviceId`) detect concurrent edits. Conflicting records transition to `syncState = "conflict"` and surface in the Conflict Resolution UI.
- **Tombstone deletions**: Deletions set `deletedAt` and `syncState = "tombstoned"` rather than hard-deleting until acknowledged across devices.
- **Vault isolation**: Password Vault (Vaultwarden/Bitwarden zero-knowledge cipher blobs) and TOTP seeds use separate encrypted sync channels and are never mixed into general entity sync.

## 2. Device Pairing & Enrollment
1. User initiates pairing in Backend Connection Manager (URL + QR token or OIDC PKCE via Authentik).
2. Mobile generates an ECDSA P-256 / Ed25519 device keypair in Keychain (iOS) / Android Keystore (Android).
3. Gateway `/api/v1/devices/pair` validates the short-lived pairing code, verifies TLS, and issues a device-bound refresh/access token pair.
4. Revoking a device in Administration marks the device `revoked = true` and invalidates its tokens immediately.

## 3. Incremental Sync Cycle
- **Push**: `POST /api/v1/sync/push` with batch of `SyncEvent` items (`eventId`, `entityType`, `entityId`, `baseVersion`, `payload`, `tombstone`). Server enforces idempotency via `eventId`.
- **Pull**: `GET /api/v1/sync/pull?since=<cursor>&deviceId=<id>` returns delta changes since last acknowledged cursor.
- **Retry**: Exponential backoff with jitter on network failure; `BackgroundTasks` (iOS) / `WorkManager` (Android) schedules deferred sync.
