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
