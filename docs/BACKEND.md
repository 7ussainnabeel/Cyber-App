# Backend & Docker Compose Architecture

## Profiles (`backend/docker-compose.yml`)
- **`core`**: `aegis-gateway` (FastAPI), `aegis-postgres` (PostgreSQL 16), `vaultwarden`, `twofauth`, `authentik-server`.
- **`cybersecurity`**: `mobsf`, `trivy-server` (extensible with Wazuh, Greenbone, TheHive).
- **`network`**: `suricata` (`network_mode: host`, `CAP_NET_RAW`, `CAP_NET_ADMIN`), `pihole`, `headscale`.
- **`productivity`**: `openproject`, `nextcloud`.
- **`collaboration`**: `mattermost`.
- **`ai`**: `ollama`, `qdrant`.
- **`complete`**: All profiles combined (recommended >=16 GB RAM, 4+ vCPU).

## Security Controls
- Mobile clients never access `/var/run/docker.sock`.
- `aegis-gateway` exposes only allowlisted management operations (`/api/v1/management/action`) with audit logging.
- Internal databases (`aegis-postgres`) are bound only to `aegis_core_net` with no host port exposure.
