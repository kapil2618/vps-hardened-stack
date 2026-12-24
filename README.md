# Self-Hosted n8n Production Stack

**Queue-mode n8n, PostgreSQL 16, Redis 7, Caddy Auto-HTTPS, Uptime Kuma, and Verified Encrypted Restic Backups—in one repeatable Docker Compose blueprint.**

Built for small agencies, automation engineers, and solo founders who want to move off expensive cloud tiers (or fragile, duct-taped servers) onto a single private VPS without sacrificing uptime, security, or disaster recovery.

---

## Why This Architecture Exists

Most quick-start self-hosted automation setups fail silently in production for four predictable reasons:

1. **Webhook bursts crash the editor:** A single n8n process handles UI, triggers, and heavy executions simultaneously.
2. **Exposed databases & OOM kills:** PostgreSQL or Redis sit on public ports or run without memory caps, letting one bad workflow starve the host.
3. **Silent disk exhaustion:** Unrotated Docker JSON logs slowly fill the VPS disk until the database corrupts or refuses writes.
4. **Untested (or broken) backups:** Teams either copy live database files (risking corruption) or forget `N8N_ENCRYPTION_KEY`, leaving every saved API credential unreadable during a real recovery.

This stack eliminates all four failure modes out of the box.

---

## System Architecture

Only **Caddy** touches the public internet. PostgreSQL, Redis, n8n, and Uptime Kuma communicate exclusively over an isolated internal Docker bridge network with zero exposed host ports.

              
                                       [ Public Internet ]
                                                │
                                       Ports 80 / 443 (TLS)
                                                ▼
                                 ┌───────────────────────────┐
                                 │     Caddy Reverse Proxy   │
                                 │     (Automatic HTTPS)     │
                                 └─────────────┬─────────────┘
                                                │
                     ══════════════════════════╪══════════════════════════
                     Internal Docker Network   │   (Zero Public Ports)
                     ══════════════════════════╪══════════════════════════
                                 ┌──────────────┴──────────────┐
                                 ▼                             ▼
                        ┌─────────────────┐           ┌─────────────────┐
                        │   n8n (Main)    │           │   Uptime Kuma   │
                        │ UI & Webhooks   │◄─ /healthz│ Health Monitor  │
                        └────────┬────────┘           └─────────────────┘
                                 │
                        ┌─────────┴─────────┐
                        ▼                   ▼
               ┌─────────────────┐ ┌─────────────────┐       ┌──────────────────────┐
               │  PostgreSQL 16  │ │     Redis 7     │◄─────►│      n8n-worker      │
               │  Primary State  │ │   Bull Queue    │       │ Isolated Job Runner  │
               └────────┬────────┘ └─────────────────┘       └──────────────────────┘
                        │
                        │  scripts/backup.sh (pg_dump -Fc + .n8n tar)
                        ▼
               ┌────────────────────────────────────────────────────────────────────┐
               │  Encrypted Restic Repository (Local / Cloudflare R2 / Backblaze)   │
               │  Verified weekly via scripts/restore-test.sh into an isolated DB   │
               └────────────────────────────────────────────────────────────────────┘
               

---

## Components & Production Guardrails

| Component | Role | Production Guardrails |
| :--- | :--- | :--- |
| **Caddy 2** | Reverse proxy & TLS | Only public entrypoint (`80`/`443`); automatic Let's Encrypt renewals |
| **n8n (Main)** | Web UI & webhook intake | Offloads executions to Redis queue; `1024m` memory cap; `/healthz` check |
| **n8n-worker** | Dedicated job execution | Isolated worker container; scales horizontally without touching the UI |
| **PostgreSQL 16** | Primary state & workflow DB | Internal network only (zero public ports); `512m` cap; `pg_isready` check |
| **Redis 7** | Execution queue broker | Append-only persistence (`AOF`), password-protected, `256m` cap |
| **Uptime Kuma** | Internal health monitoring | Polls internal endpoints over the Docker network; `256m` cap |

**Global Safeguards:** Every container enforces `10m × 3` JSON log rotation and explicit memory limits so no single service can exhaust disk space or trigger host-wide OOM kills.

---

## Automated Backup & Verified Disaster Recovery

An untested backup is just a guess. This repository includes two production scripts designed for unattended `cron` or `systemd` execution:

* **`scripts/backup.sh`**
  * Runs a non-blocking, zero-downtime `pg_dump --format=custom` inside the PostgreSQL container (`docker compose exec -T`).
  * Archives the `.n8n` data directory alongside the database dump.
  * Encrypts and deduplicates both into a **Restic** repository.
  * Automatically prunes old snapshots (**7 daily, 4 weekly, 12 monthly**) and wipes the temporary staging directory on exit—even if an error occurs.

* **`scripts/restore-test.sh`**
  * Verifies Restic repository integrity (`restic check`).
  * Pulls the latest encrypted snapshot into a temporary directory.
  * Spins up a brand-new isolated test database inside PostgreSQL, runs `pg_restore --exit-on-error`, verifies that workflow tables loaded cleanly, and drops the temporary database—proving recoverability with zero impact on live data.

---

## Repository Structure

```text
vps-hardened-stack/
├── docker-compose.yml       # Queue-mode n8n, Postgres 16, Redis 7, Caddy, Uptime Kuma
├── Caddyfile                # Environment-driven reverse proxy rules
├── .env.example             # Local testing & production VPS configuration template
├── .gitignore               # Prevents .env secrets and local backups/ from ever committing
├── hardening.md             # Fresh Ubuntu 24.04 / Debian 12 VPS hardening checklist
├── scripts/
    ├── backup.sh            # Zero-downtime pg_dump + .n8n archive -> encrypted Restic
    └── restore-test.sh      # Automated restore verification drill into a temporary DB
└── docs/
    ├── handoff-runbook.md   # Client handoff checklist & operational runbook
    ├── intake.md            # Pre-deployment client intake questionnaire
    └── scope-and-pricing.md # Service scope, deliverables, and pricing guide
```

---

## Quick Start (Local Verification)

Verify the entire stack, health monitoring, and backup/restore pipeline locally before touching a live server.

**Prerequisites:** Docker Engine + Docker Compose plugin, `restic`, and `openssl`.

1. **Configure environment variables:**
   ```bash
   cp .env.example .env
   ```
   Generate a real 32-byte hex key and paste it into `N8N_ENCRYPTION_KEY` in `.env`:
   ```bash
   openssl rand -hex 32
   ```

2. **Boot the stack and verify container health:**
   ```bash
   docker compose up -d
   docker compose ps
   ```

3. **Open the services locally:**
   * **n8n:** `http://localhost:8080`
   * **Uptime Kuma:** `http://localhost:8081` — add an HTTP(s) monitor pointing to `http://n8n:5678/healthz` (or `http://n8n:5678/healthz/readiness` to verify PostgreSQL connectivity as well).

4. **Run an encrypted backup and automated restore drill:**
   ```bash
   chmod +x scripts/backup.sh scripts/restore-test.sh
   ./scripts/backup.sh
   ./scripts/restore-test.sh
   ```
   A successful run prints `RESTORE TEST PASSED` along with the snapshot ID, restored table count, and workflow count.

---

## Production VPS Cutover Checklist

When migrating a live workload onto a fresh Ubuntu/Debian VPS:

1. **Harden the host:** Complete `hardening.md` (non-root `deploy` user, SSH key-only login, UFW firewall, Fail2Ban, `ufw-docker`, and 2 GB swapfile).
2. **Configure DNS:** Point `n8n.<domain>` and `status.<domain>` A-records to the VPS IP address.
3. **Enable production ports:** In `docker-compose.yml`, uncomment `80:80` and `443:443` under `caddy` and comment out `8080`/`8081`.
4. **Switch `.env` to Production Mode:**
   * Replace Local Testing Mode variables with Production Mode (`https`, real domains, `N8N_SECURE_COOKIE=true`).
   * Point `RESTIC_REPOSITORY` to an off-site S3-compatible bucket (such as Cloudflare R2 or Backblaze B2) and set `AWS_ACCESS_KEY_ID` / `AWS_SECRET_ACCESS_KEY`.
5. **Separate key custody:** Store `N8N_ENCRYPTION_KEY` and `RESTIC_PASSWORD` in an external password manager—never solely on the VPS.
6. **Automate backups & drills:** Schedule `scripts/backup.sh` daily and `scripts/restore-test.sh` weekly via `cron` or a `systemd` timer.
