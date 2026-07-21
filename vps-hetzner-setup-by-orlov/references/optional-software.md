# Additional Software Recipes

Deploy only what the user explicitly requests. The base hardening
procedure in `SKILL.md` intentionally avoids pulling in any of these —
each additional package increases the attack surface and creates
another item to keep updated.

All commands below assume Remote mode (`ssh {nickname}`). For Local
mode, drop the `ssh {nickname}` prefix and execute directly.

## Docker + Docker Compose

```bash
ssh {nickname} "curl -fsSL https://get.docker.com | bash"
ssh {nickname} "sudo systemctl enable docker"
ssh {nickname} "sudo usermod -aG docker {username}"
# A fresh login session is required for the docker group to activate.

# Verify installation
ssh {nickname} "docker --version && docker compose version"
```

After logging back in, the user can run `docker` without `sudo`.
Until then, prefix all Docker commands with `sudo docker`.

## Node.js (via nvm)

Using `nvm` isolates Node.js from system-level paths, preventing
a bad Node upgrade from breaking system utilities that might depend
on Node internally (uncommon but possible).

```bash
ssh {nickname} "curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.1/install.sh | bash"
ssh {nickname} "source ~/.bashrc && nvm install --lts && node --version && npm --version"
```

## Python + pip + venv

```bash
ssh {nickname} "sudo apt install -y python3 python3-pip python3-venv"
ssh {nickname} "python3 --version"
```

For application development, always use a virtualenv (`python3 -m venv
.venv`) — modern Debian/Ubuntu versions enforce PEP 668, which
restricts direct `pip install` outside virtual environments.

## Nginx

```bash
ssh {nickname} "sudo apt install -y nginx"
ssh {nickname} "sudo systemctl enable nginx"
ssh {nickname} "sudo ufw allow 'Nginx Full'"
```

### Nginx Reverse Proxy Configuration Template

Save this as `/etc/nginx/sites-available/{domain}`:

```nginx
server {
    listen 80;
    server_name YOUR_DOMAIN;

    location / {
        proxy_pass http://localhost:YOUR_PORT;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection 'upgrade';
        proxy_set_header Host $host;
        proxy_cache_bypass $http_upgrade;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }
}
```

Enable the site:

```bash
ssh {nickname} "sudo nano /etc/nginx/sites-available/{domain}"
# Paste the template above, replace YOUR_DOMAIN and YOUR_PORT, save.
ssh {nickname} "sudo ln -sf /etc/nginx/sites-available/{domain} /etc/nginx/sites-enabled/{domain}"
ssh {nickname} "sudo nginx -t && sudo systemctl reload nginx"
```

Running `nginx -t` before reload is essential — a malformed config
without this check would crash nginx on reload, potentially taking
down all other sites it was serving.

## Certbot (Free SSL via Let's Encrypt)

```bash
ssh {nickname} "sudo apt install -y certbot python3-certbot-nginx"
ssh {nickname} "sudo certbot --nginx -d {domain}"
# Automatic renewal is configured during installation.
ssh {nickname} "sudo certbot renew --dry-run"
```

Running the dry-run test at least once is worthwhile — silent renewal
failures are a notorious source of "site suddenly stopped working"
incidents months down the line.

## PM2 (Node.js Process Manager)

```bash
ssh {nickname} "npm install -g pm2"
ssh {nickname} "pm2 startup systemd -u {username} --hp /home/{username}"

# Usage examples:
ssh {nickname} "pm2 start app.js --name myapp"
ssh {nickname} "pm2 save"
ssh {nickname} "pm2 list"
ssh {nickname} "pm2 logs myapp"
```

Running `pm2 save` is mandatory — without it, `pm2 startup` won't
have any process list to restore after a server reboot.

## Swap Space (for low-RAM servers)

Recommended when the VPS has 1 GB of RAM or less. On machines with
more memory, swap usage typically indicates a memory leak — fixing
the leak is the correct approach rather than masking it with swap.

```bash
ssh {nickname} "sudo fallocate -l 2G /swapfile"
ssh {nickname} "sudo chmod 600 /swapfile"
ssh {nickname} "sudo mkswap /swapfile"
ssh {nickname} "sudo swapon /swapfile"
ssh {nickname} "echo '/swapfile none swap sw 0 0' | sudo tee -a /etc/fstab"
ssh {nickname} "free -h"
```

## Automated Remote Backups via Rclone (Google Drive)

Safeguard web application data, databases, and system configuration by backing up off-site to Google Drive.

### 1. Install Rclone

```bash
ssh {nickname} "curl https://rclone.org/install.sh | sudo bash"
ssh {nickname} "rclone --version"
```

### 2. Configure Google Drive Remote

Run `rclone config` interactively on the server (or locally and copy the config token):

```bash
ssh {nickname} "rclone config"
```

1. Type `n` for **New remote**.
2. Name it: `gdrive`
3. Choose storage type: Select **Google Drive** (usually option `18` or `drive`).
4. Leave `client_id` and `client_secret` blank (or provide custom GCP OAuth credentials).
5. Choose scope: `1` (**Full access**).
6. Auto config: Choose `N` if working over SSH without a browser on the remote server. On your local machine, run `rclone authorize "drive"` and paste the generated JSON auth code into the prompt.
7. Confirm setup.

Test the connection:

```bash
ssh {nickname} "rclone lsd gdrive:"
```

### 3. Create Automated Backup Script

Before creating the script, ask the user:
- **Which directories to back up** (e.g., `/home/{username}/myproject`,
  `/var/www`, `/opt/app`) — these go into the `BACKUP_SOURCES` array.
- **Whether MySQL and/or PostgreSQL are used** — the script handles
  both automatically if the tools are installed.

Save as `/usr/local/bin/backup-to-gdrive.sh` on the server:

```bash
ssh {nickname} "sudo tee /usr/local/bin/backup-to-gdrive.sh << 'EOF'
#!/usr/bin/env bash
set -euo pipefail

BACKUP_DIR=\"/tmp/vps-backup-\$(date +%Y%m%d-%H%M%S)\"
ARCHIVE_NAME=\"vps-backup-\$(date +%Y%m%d).tar.gz\"
REMOTE_DEST=\"gdrive:vps-backups\"

# === CUSTOMISE: directories to include in backups ===
BACKUP_SOURCES=(
    {USER_PROJECT_DIRS}  # e.g. /home/{username}/myproject /var/www
)

mkdir -p \"\${BACKUP_DIR}\"

# 1. Backup system configs
mkdir -p \"\${BACKUP_DIR}/configs\"
cp -r /etc/nginx /etc/ssh /etc/ufw /etc/fail2ban \"\${BACKUP_DIR}/configs/\" 2>/dev/null || true

# 2. Backup user-specified project directories
for src in \"\${BACKUP_SOURCES[@]}\"; do
    [ -d \"\${src}\" ] && cp -r \"\${src}\" \"\${BACKUP_DIR}/\" 2>/dev/null || true
done

# 3. Backup databases (if installed)
if command -v mysqldump >/dev/null 2>&1; then
    mysqldump --all-databases | gzip > \"\${BACKUP_DIR}/all-mysql.sql.gz\" 2>/dev/null || true
fi
if command -v pg_dumpall >/dev/null 2>&1; then
    sudo -u postgres pg_dumpall | gzip > \"\${BACKUP_DIR}/all-pg.sql.gz\" 2>/dev/null || true
fi

# 4. Compress archive
tar -czf \"/tmp/\${ARCHIVE_NAME}\" -C \"\${BACKUP_DIR}\" .

# 5. Sync to Google Drive
rclone copy \"/tmp/\${ARCHIVE_NAME}\" \"\${REMOTE_DEST}\"

# 6. Cleanup temporary local archives
rm -rf \"\${BACKUP_DIR}\" \"/tmp/\${ARCHIVE_NAME}\"

# 7. Retention policy: delete old backup archives on Google Drive (30 days)
rclone delete \"\${REMOTE_DEST}\" --min-age 30d --include \"vps-backup-*.tar.gz\"

echo \"[OK] Backup completed and synced to \${REMOTE_DEST}/\${ARCHIVE_NAME}\"
EOF"
ssh {nickname} "sudo chmod +x /usr/local/bin/backup-to-gdrive.sh"
```

### 4. Schedule Weekly Automatic Backup (Tuesdays at 03:00 AM)

Run the backup script automatically every Tuesday at 03:00 AM:

```bash
ssh {nickname} "sudo tee /etc/cron.d/rclone-gdrive-backup << 'EOF'
0 3 * * 2 root /usr/local/bin/backup-to-gdrive.sh >> /var/log/rclone-backup.log 2>&1
EOF"
ssh {nickname} "sudo chmod 644 /etc/cron.d/rclone-gdrive-backup"
```

## Coolify (Self-hosted Heroku/Netlify Alternative)

Coolify is a popular self-hosted platform. It runs inside Docker but requires SSH connection to the host (`host.docker.internal` on port 22) as the `root` user to manage resources. 

Because we locked down SSH and root access in `SKILL.md`, you must apply this custom configuration to make Coolify work:

### 1. Install Coolify

Run the official installer on the server:

```bash
ssh {nickname} "curl -fsSL https://get.coollabs.io/coolify/install.sh | bash"
```

### 2. Add Coolify SSH Key to Root

After loading the Coolify UI (usually at `http://{SERVER_IP}:8000`), copy the public key shown on the server settings page (e.g. `ssh-ed25519 AAAAC3...`), and add it to the host's root authorized keys:

```bash
ssh {nickname} "echo 'COOLIFY_PUBLIC_KEY' | sudo tee -a /root/.ssh/authorized_keys"
ssh {nickname} "sudo chmod 700 /root/.ssh && sudo chmod 600 /root/.ssh/authorized_keys && sudo chown -R root:root /root/.ssh"
```

### 3. Allow Root SSH Login only from Local/Docker IPs

To keep the server secure, root SSH access must remain disabled from the public internet. However, we can allow key-based root login exclusively for local connections (like the Coolify container).

Update `/etc/ssh/sshd_config.d/99-hardening.conf` on the server:

```bash
ssh {nickname} "sudo cat << 'EOF' | sudo tee /etc/ssh/sshd_config.d/99-hardening.conf
PermitRootLogin no
PasswordAuthentication no
PubkeyAuthentication yes

# Allow root login only from localhost and Docker networks
Match Address 127.0.0.1,::1,10.0.0.0/8,172.16.0.0/12,192.168.0.0/16
    PermitRootLogin prohibit-password

Match all
EOF"
ssh {nickname} "sudo sshd -t && sudo systemctl restart ssh"
```

### 4. Ensure fail2ban Ignores Local Container Connections

Verify that `/etc/fail2ban/jail.local` has `ignoreip` configured with local ranges (this is already set by default if you followed Step 14), so fail2ban doesn't ban the Coolify container:

```ini
[DEFAULT]
ignoreip = 127.0.0.1/8 ::1 10.0.0.0/8 172.16.0.0/12 192.168.0.0/16
```
