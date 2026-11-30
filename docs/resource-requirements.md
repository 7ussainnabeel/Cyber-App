# Resource Requirements & Deployment Profiles

> **Phase 1 Deliverable** — Hardware and memory budgets for Raspberry Pi 4 Model B (8GB) and Proxmox VE profiles.

## 1. Raspberry Pi 4 Model B (8GB RAM, ARM64) Profile

- **OS:** Raspberry Pi OS Lite 64-bit (Bookworm) or Ubuntu Server 24.04 ARM64.
- **Storage:** USB 3.0 / NVMe SSD strongly preferred (SD cards degrade rapidly under database/log writes).
- **Target Memory Budget:** Keep baseline core + selected lightweight services under **5.5 GB RAM** to leave headroom for OS page cache and bursts.

| Service Group | Default on RPi 8GB | Est. RAM | Notes |
| :--- | :--- | :--- | :--- |
| Core Backend + Postgres/SQLite + Redis | Enabled | ~600 MB | Core API, sync, audit |
| Web Dashboard (Static + Reverse Proxy) | Enabled | ~150 MB | Caddy/Nginx + SPA |
| Vaultwarden + 2FAuth | Enabled | ~250 MB | Isolated vault containers |
| IT-Tools + Knowledge Center | Enabled | ~200 MB | Lightweight static/API |
| Pi-hole + Headscale | Optional | ~200 MB | Network services |
| Nmap / Trivy / Gitleaks / Nuclei (On-demand) | On-demand | Burst ~500 MB | Ephemeral worker containers |
| Wazuh / Greenbone / MobSF / AFFiNE / Ollama | **Disabled by default** | 2–8+ GB each | Exceeds 8GB budget if co-located |

## 2. Proxmox VE (Dedicated Ubuntu/Debian VM, AMD64) Profile

- **Deployment Rule:** Install inside a dedicated Ubuntu/Debian VM, **not** directly on the Proxmox VE host. Document LXC nesting/AppArmor limitations before using LXC.
- **Recommended VM Specs (Full Stack):**
  - **Core + IT + Security Light:** 4 vCPU, 8 GB RAM, 80 GB SSD.
  - **Full Cybersecurity (Wazuh + Suricata + Greenbone + MobSF):** 8–16 vCPU, 24–32 GB RAM, 250+ GB NVMe SSD.
  - **Local AI (Ollama + Qdrant):** +8–16 GB RAM (or GPU passthrough).
