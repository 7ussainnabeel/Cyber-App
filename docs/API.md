# Backend Gateway API (`backend/gateway/app.py`)

| Method | Path | Description |
|---|---|---|
| `GET` | `/health` | Returns gateway health, version, and supported profiles |
| `POST` | `/api/v1/devices/pair` | Pairs a mobile device using `AEGIS_PAIRING_TOKEN` |
| `POST` | `/api/v1/devices/{device_id}/revoke` | Revokes a paired device immediately |
| `POST` | `/api/v1/sync/push` | Idempotent ingestion of `SyncEvent` batches (`eventId` deduplication) |
| `GET` | `/api/v1/sync/pull` | Incremental entity delta pull (optional `entityType` filter) |
| `POST` | `/api/v1/management/action` | Executes allowlisted management actions (`health_check`, `list_profiles`, `backup_status`) |
