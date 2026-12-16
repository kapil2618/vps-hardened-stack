# Flat-Rate Offer: Self-Hosted Automation Stack & Backup Hardening

## Pricing Tiers
- **Tier 1 — Fresh Production Deployment ($250 flat):** Brand-new VPS hardened and configured with the full queue-mode stack, TLS, monitoring, and tested off-site backups.
- **Tier 2 — Live Migration + Cutover ($350 flat):** Everything in Tier 1 plus migrating existing workflows, credentials, and database from an existing n8n Cloud or VPS instance with parallel staging verification and zero-risk rollback plan.
- **Optional Monthly Maintenance ($75 / month):** Monthly pinned-version security updates, disk/RAM health review, and one verified off-site backup restore test report per month.

## Included Deliverables
1. **Hardened VPS Baseline:** Non-root deploy user, SSH key-only login, UFW firewall + Docker port protection, Fail2Ban, automatic OS security patches, and swap safety net.
2. **Production Container Stack:** Docker Compose running n8n (main + dedicated worker), PostgreSQL 16, Redis 7, Caddy (auto-HTTPS), and Uptime Kuma on an isolated internal network with memory caps and log rotation.
3. **Automated Encrypted Off-Site Backups:** Daily `pg_dump` + `.n8n` archive pushed via Restic to client-owned S3/R2/B2 storage with 7-daily / 4-weekly / 12-monthly retention.
4. **Live Disaster-Recovery Proof:** One executed restore drill into an isolated database with screenshot/log verification before final payment.
5. **1-Page Handoff Runbook + Clean Offboarding:** Operations cheat sheet plus removal of temporary contractor SSH keys once signed off.

## Out of Scope (Quoted Separately)
- Rebuilding, debugging, or authoring custom n8n workflows or third-party API logic
- Migrating business email servers or modifying `MX`/`SPF`/`DKIM` email DNS records
- Custom application development outside the infrastructure stack
- 24/7 on-call pager or SLA response times

## Payment & Timeline
- **Turnaround:** 2-3 business days from completed intake checklist
- **Payment Terms:** 50% upfront to begin provisioning ($125 / $175), 50% upon verified live deployment and restore test
- **Payment Method:** Direct Wise transfer to personal bank account (client covers transfer fee)