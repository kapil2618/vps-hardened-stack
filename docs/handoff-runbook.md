# Production Operations & Handoff Runbook

**Client:** [Client Name]  
**Delivered:** [YYYY-MM-DD]  
**VPS Provider & IP:** [Provider] — `[VPS_IP]`  
**Stack Directory:** `/opt/vps-hardened-stack`  

---

## 1. Service Endpoints & Versions
| Service | URL / Network | Pinned Image / Role |
| :--- | :--- | :--- |
| **n8n Editor & Webhooks** | `https://n8n.[clientdomain.com]` | `n8nio/n8n:2.50.6` (Main + Worker) |
| **Uptime Kuma** | `https://status.[clientdomain.com]` | `louislam/uptime-kuma:1` |
| **PostgreSQL** | Internal Docker network only | `postgres:16-alpine` |
| **Redis** | Internal Docker network only | `redis:7-alpine` |
| **Reverse Proxy** | Public ports `80` / `443` only | `caddy:2-alpine` |

---

## 2. Critical Secret Custody (Keep Off-Server)
Store these two secrets in your team password manager (1Password / Bitwarden) **outside** this VPS:
1. **`N8N_ENCRYPTION_KEY`** — Required to decrypt saved n8n credentials after any database restore.
2. **`RESTIC_PASSWORD`** — Required to unlock your encrypted off-site backup repository.

Without both keys, backups cannot be decrypted or restored.

---

## 3. Backup & Verification Schedule
- **Daily Automated Backup:** Runs `./scripts/backup.sh` nightly at `02:00 UTC` -> encrypted Restic snapshot pushed to `[R2/B2 Bucket Name]`.
- **Retention Policy:** 7 daily, 4 weekly, 12 monthly snapshots automatically pruned.
- **Last Verified Restore Drill:** `[YYYY-MM-DD]` — Snapshot `[ID]` restored cleanly into an isolated test database (`RESTORE TEST PASSED`).

---

## 4. Day-to-Day Commands
Run all commands inside `/opt/vps-hardened-stack` as user `deploy`:

| Task | Command |
| :--- | :--- |
| **Check container status & health** | `docker compose ps` |
| **View last 100 lines of n8n logs** | `docker compose logs --tail=100 n8n n8n-worker` |
| **Restart n8n without touching data** | `docker compose restart n8n n8n-worker` |
| **Check disk & memory usage** | `df -h && free -h` |
| **Run a manual backup right now** | `./scripts/backup.sh` |
| **Run a safe restore test drill** | `./scripts/restore-test.sh` |

---

## 5. Safe Upgrade & Rollback Rules
1. **Always back up first:** Run `./scripts/backup.sh` before changing any version tag.
2. **Pin versions explicitly:** Update the exact version tag in `docker-compose.yml` (avoid `:latest`), then run `docker compose pull && docker compose up -d`.
3. **Never delete volumes:** Never run `docker compose down -v` — the `-v` flag permanently deletes database and n8n volumes.
4. **Rollback properly:** Because n8n upgrades apply forward database migrations, roll back by restoring the pre-upgrade PostgreSQL backup rather than only reverting the container tag.

---

## 6. Post-Delivery Security Sign-Off
- [ ] Client verified login to n8n and Uptime Kuma over HTTPS
- [ ] Client received and tested an Uptime Kuma alert notification
- [ ] Client saved `N8N_ENCRYPTION_KEY` and `RESTIC_PASSWORD` in an external password manager
- [ ] Temporary contractor SSH key removed from `/home/deploy/.ssh/authorized_keys`