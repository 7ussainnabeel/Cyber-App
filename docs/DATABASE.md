# Database Architecture

## 1. Mobile Local Databases (Offline-First)
- **General Entity Store** (`aegis_core.sqlite` on iOS & Android):
  - `entities`: `id`, `entity_type`, `title`, `search_text`, `payload_json`, `version`, `sync_state`, `deleted_at`, `updated_at`.
  - `sync_queue`: `event_id`, `entity_type`, `entity_id`, `base_version`, `payload_json`, `is_tombstone`, `created_at`.
  - `audit_logs`: `id`, `actor`, `action`, `target`, `created_at`.
- **Isolated Password Vault** (`vault.aegisenc`):
  - Physically separate file encrypted with PBKDF2-HMAC-SHA256 + AES-256-GCM. Never indexed in `entities.search_text`.
- **Isolated TOTP/HOTP Store**:
  - Stored in Apple Keychain / Android Keystore; never stored in general tables.

## 2. Backend Databases
- `aegis-postgres` (PostgreSQL 16) serves `aegis-gateway` and `authentik-server` on the internal `aegis_core_net` bridge network.
- Upstream services that maintain their own databases (Vaultwarden SQLite, 2FAuth, OpenProject, Nextcloud, Mattermost, Qdrant) retain their native schemas without breaking upstream compatibility.
