# Synchronization & Conflict Resolution

See `shared/synchronization-protocol/SYNC_PROTOCOL.md` for the full wire specification.
- Writes always commit locally first and append an idempotent `SyncEvent` to `sync_queue`.
- Deletions use tombstones (`deleted_at`, `sync_state = 'tombstoned'`).
- Conflicting versions are flagged (`syncState = 'conflict'`) rather than silently overwritten.
- Vault and TOTP synchronization remain strictly separated from general entity sync.
