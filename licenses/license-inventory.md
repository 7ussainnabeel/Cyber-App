# License Inventory & Compliance Policy

> **Phase 1 Deliverable** — License tracking and compliance rules for all integrated open-source projects.
> **Important:** Exact `LICENSE` / `NOTICE` files and dual-license terms must be verified against each pinned upstream commit when repositories are acquired into `repositories/upstream/`.

## Compliance Rules

1. Preserve all upstream copyright notices, `LICENSE` files, and `NOTICE` files in `licenses/`.
2. Separate copyleft services (e.g., AGPLv3, GPLv2/v3) behind clean service boundaries (containers, REST/gRPC APIs, or CLI workers) unless the consuming module is license-compatible.
3. Never strip attribution or relicense upstream code under a false license.
4. Maintain a CycloneDX/SPDX SBOM alongside this inventory before production release.

## License Classification Matrix

| Category | Integration Boundary Rule | Examples (Expected — Verify on Acquisition) |
| :--- | :--- | :--- |
| **Permissive (MIT, Apache-2.0, BSD-2/3-Clause, ISC)** | Direct library/source reuse, adapter, or container permitted with attribution preserved. | Trivy (Apache-2.0), Nuclei (MIT), Gitleaks (MIT), Qdrant (Apache-2.0), Ollama (MIT), IT-Tools (GPL-3.0 — *verify!*), Appwrite (BSD-3-Clause), AFFiNE (MIT/EE — *verify!*), draw.io Desktop (Apache-2.0), Snipe-IT (AGPL-3.0 — *verify!*) |
| **Weak Copyleft (LGPL, MPL-2.0)** | Service boundary or dynamic linking; modifications to upstream files must remain under upstream license. | Keycloak (Apache-2.0), KeePassXC (GPL — *verify!*) |
| **Strong / Network Copyleft (GPL-2.0/3.0, AGPL-3.0)** | Isolate as separate container/process communicating over documented APIs; if forked, publish corresponding source under the same license. | Wazuh (GPL-2.0), Suricata (GPL-2.0), Greenbone (GPL/AGPL), MobSF (GPL-3.0), Vaultwarden (GPL-3.0), 2FAuth (AGPL-3.0), Authentik (MIT/Enterprise — *verify!*), Nextcloud (AGPL-3.0) |
| **Proprietary / Platform SDK** | Used only on eligible vendor platforms via native bridges; no redistribution of proprietary SDKs. | Apple Foundation Models, App Intents, Vision, Core ML |

## Verification Checklist (Per Repository)

When acquiring each repository into `repositories/upstream/<name>`:
- [ ] Record exact SPDX license identifier(s) from upstream `LICENSE`.
- [ ] Check for Enterprise/EE directories or dual-licensing restrictions (e.g., Authentik, AFFiNE, Mattermost, Plane).
- [ ] Copy upstream `LICENSE` and `NOTICE` into `licenses/<name>/`.
- [ ] Update `docs/repository-manifest.md` and `licenses/sbom.md`.
