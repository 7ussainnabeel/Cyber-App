# Repositories Directory

Per **Section 2.2** of the Master Prompt:

- `upstream/` — Original, unmodified clones of every upstream Git repository acquired by [acquire-repositories.sh](file:///Users/7ussain_nabeel/Coding%20Projects/Projects/Cyber-App/scripts/acquire-repositories.sh) (gitignored from the main monorepo commit history; tracked via `deployment/manifests/acquired-repos.tsv` and `licenses/`).
- `forks/modified/` — Source-modified upstream forks (e.g., refactored database layers or unified auth hooks).
- `forks/unified/` — Consolidated modules merged into the unified platform.
- `forks/adapters/` — Service boundary adapters where upstream engines cannot share the primary PostgreSQL database directly.
