# VPS Hardening Runbook (Ubuntu 24.04 / Debian 12)

Run these steps in order on a fresh VPS before deploying the application stack.

---

## 1. Update the OS and Install Baseline Packages
Log in as `root` on the fresh server (`ssh root@<VPS_IP>`) and install essential tools:

```bash
apt update && apt upgrade -y
apt install -y ufw fail2ban curl git restic ca-certificates gnupg unattended-upgrades
```

---

## 2. Create a Non-Root `deploy` User
Create a dedicated `deploy` user, grant `sudo` access, copy your SSH authorized keys, and add the user to the `docker` group (once Docker is installed):

```bash
adduser deploy
usermod -aG sudo deploy
rsync --archive --chown=deploy:deploy ~/.ssh /home/deploy

# After installing Docker:
usermod -aG docker deploy
```

Verify you can log in as `deploy` and use `sudo` in a **separate terminal** before locking down SSH:

```bash
ssh deploy@<VPS_IP>
sudo whoami
```

---

## 3. Harden SSH (Key-Only Login)
Create a drop-in SSH config file to disable root login and password authentication, then validate and reload `sshd`:

```bash
cat <<'EOF' | sudo tee /etc/ssh/sshd_config.d/99-hardening.conf
PermitRootLogin no
PasswordAuthentication no
KbdInteractiveAuthentication no
PubkeyAuthentication yes
EOF

sudo sshd -t && sudo systemctl reload ssh
```

Keep your current session open and confirm you can still open a new SSH session as `deploy`.

---

## 4. Configure UFW Firewall + `ufw-docker`
Allow only SSH (22), HTTP (80), and HTTPS (443), enable UFW, and install `ufw-docker` so Docker port mappings do not bypass UFW rules:

```bash
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw allow 22/tcp
sudo ufw allow 80/tcp
sudo ufw allow 443/tcp
sudo ufw enable
sudo ufw status verbose
```

Install `ufw-docker` so Docker containers cannot bypass UFW:

```bash
sudo wget -O /usr/local/bin/ufw-docker \
  https://github.com/chaifeng/ufw-docker/raw/master/ufw-docker
sudo chmod +x /usr/local/bin/ufw-docker
sudo ufw-docker install
sudo systemctl restart ufw
```

---

## 5. Enable Fail2Ban for `sshd`
Configure a local jail for SSH brute-force protection and enable the service:

```bash
cat <<'EOF' | sudo tee /etc/fail2ban/jail.local
[DEFAULT]
bantime  = 1h
findtime = 10m
maxretry = 5

[sshd]
enabled  = true
backend  = systemd
EOF

sudo systemctl enable --now fail2ban
sudo fail2ban-client status sshd
```

---

## 6. Create a 2 GB Swapfile (Persisted in `/etc/fstab`)
Allocate a 2 GB swapfile to reduce the risk of out-of-memory kills on small VPS instances:

```bash
sudo fallocate -l 2G /swapfile
sudo chmod 600 /swapfile
sudo mkswap /swapfile
sudo swapon /swapfile
echo '/swapfile none swap sw 0 0' | sudo tee -a /etc/fstab
swapon --show && free -h
```
