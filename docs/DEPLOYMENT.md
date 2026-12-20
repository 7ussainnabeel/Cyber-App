# Deployment Compatibility Guide

## Supported Linux Hosts
1. **Ubuntu Server 22.04 / 24.04 LTS & Debian 12**: Recommended for all profiles (`core` through `complete`).
2. **Proxmox VE**: Deploy inside an Ubuntu/Debian VM (QEMU/KVM) rather than unprivileged LXC if running Docker-in-Docker or `suricata` packet capture.
3. **Raspberry Pi 4/5 (arm64, 4–8 GB RAM)**: Suitable for `core` (without heavy Authentik/OpenProject) + `pihole` + `headscale` + `vaultwarden`. Avoid `mobsf`, `openproject`, and large `ollama` models on Pi.

## Quick Start
```bash
cd backend
./scripts/install.sh
./scripts/configure.sh
./scripts/start.sh core
./scripts/health-check.sh
```
`./scripts/uninstall.sh` stops and removes containers while preserving persistent Docker volumes and user data.
