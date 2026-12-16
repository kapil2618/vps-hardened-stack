# Client Migration & Hardening Intake Checklist

Complete before provisioning or cutover. All infrastructure accounts remain under client ownership.

## 1. Current Setup & Target Goal
- [ ] **Current host / platform:** (e.g., n8n Cloud, Zapier, Render, existing VPS)
- [ ] **Current monthly spend:** $_____ / month
- [ ] **Approximate workload:** _____ active workflows | _____ monthly executions
- [ ] **Database currently in use:** (SQLite / PostgreSQL / Managed Cloud / Fresh Install)
- [ ] **Primary goal:** (Cut cloud bill / Fix crashes / Add verified backups / Fresh setup)

## 2. Client-Owned Accounts & Provisioning
- [ ] **Fresh VPS provisioned (Ubuntu 24.04 LTS or Debian 12):** Minimum 2 vCPU / 4 GB RAM / 40 GB SSD recommended for queue mode + PostgreSQL + Redis
- [ ] **Temporary SSH access:** Contractor public SSH key added for setup (removed at handoff)
- [ ] **DNS registrar access or contact:** Person who can add two DNS A-records (`n8n.` and `status.`)
- [ ] **Off-site backup bucket:** Cloudflare R2 or Backblaze B2 bucket with scoped API key + secret
- [ ] **Alert destination:** Telegram chat ID, Slack webhook, or email for Uptime Kuma downtime alerts

## 3. Breakage & Integration Audit (Existing Migrations Only)
- [ ] **Existing `N8N_ENCRYPTION_KEY` located:** Required to decrypt existing credentials after restore
- [ ] **Webhook / OAuth callbacks listed:** External apps (Stripe, Google, Slack, CRM) that depend on the current domain URL
- [ ] **IP allowlists checked:** Any third-party APIs or databases restricted to the old server's IP address
- [ ] **Email confirmation:** Confirm business email (`MX`/`SPF`) is hosted separately and will NOT be modified during this migration

## 4. Cutover & Rollback Agreement
- [ ] **DNS TTL lowered to 300 seconds:** Completed 24-48 hours before cutover (for domain transfers)
- [ ] **Preferred cutover window:** Date/time + timezone (30-minute low-traffic window)
- [ ] **Rollback rule agreed:** Old server/cloud plan stays active (paused, not deleted) for 72 hours after cutover