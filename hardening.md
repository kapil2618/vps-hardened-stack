# VPS Hardening Runbook (Ubuntu 24.04 / Debian 12)

Run these steps in order on a fresh VPS before deploying the application stack.

---

## 1. Update the OS and Install Baseline Packages
Log in as `root` on the fresh server (`ssh root@<VPS_IP>`) and install essential tools:

```bash
apt update && apt upgrade -y
apt install -y ufw fail2ban curl git restic ca-certificates gnupg unattended-upgrades