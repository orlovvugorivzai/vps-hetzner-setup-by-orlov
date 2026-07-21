# Server Security Audit

Use this reference when the user wants to verify the security posture
of an existing server, or as a post-setup validation after completing
`SKILL.md` Step 14. Three progressively deeper audit tiers are
available — choose the appropriate level based on the time budget
and stop early if the quick tier already reveals critical issues.

All commands below assume Remote mode (`ssh {nickname}`). For Local
mode, omit the SSH prefix and run commands directly.

## Quick Tier (~30 seconds)

Surface-level check: confirms whether the lockdown is in effect and
the firewall is active.

```bash
# SSH hardening — expected values: "no" / "no"
ssh {nickname} "grep -E 'PermitRootLogin|PasswordAuthentication' /etc/ssh/sshd_config /etc/ssh/sshd_config.d/*.conf 2>/dev/null"

# Listening ports
ssh {nickname} "ss -tlnp | head -20"

# Brute-force activity indicator (count of failed login attempts)
ssh {nickname} "grep 'Failed password' /var/log/auth.log 2>/dev/null | wc -l || journalctl _SYSTEMD_UNIT=ssh.service _SYSTEMD_UNIT=sshd.service 2>/dev/null | grep -i 'failed' | wc -l"

# Firewall — expected: "Status: active"
ssh {nickname} "sudo ufw status || sudo iptables -L -n | head -20"

# fail2ban — expected: "active (running)"
ssh {nickname} "sudo systemctl status fail2ban --no-pager 2>/dev/null"
```

## Standard Tier (~2 minutes)

Adds patch status, SSL certificate health, shell access review,
and recent login history.

```bash
# Pending security patches
ssh {nickname} "apt list --upgradable 2>/dev/null | head -10"

# SSL certificate expiry dates
ssh {nickname} "find /etc/letsencrypt/live -name 'cert.pem' -exec openssl x509 -enddate -noout -in {} \\; 2>/dev/null"

# Disk and memory utilisation
ssh {nickname} "df -h | grep -E '^/dev|Filesystem' && free -h"

# Accounts with interactive shell access
ssh {nickname} "grep -E '/bin/(bash|sh|zsh)' /etc/passwd"

# Recent login activity
ssh {nickname} "last -10"
```

## Deep Tier (~5 minutes)

Targets the kind of compromise that hides in plain sight — rogue
cron entries, world-writable files in web directories, unusual
processes.

```bash
# Top CPU-consuming processes (may reveal crypto miners)
ssh {nickname} "ps aux --sort=-%cpu | head -15"

# World-writable files in web roots
ssh {nickname} "find /var/www -type f -perm -002 2>/dev/null | head -10"

# All services listening on network ports (named)
ssh {nickname} "ss -tlnp"

# All cron jobs across all users — common backdoor hiding spot
ssh {nickname} "for user in \$(cut -f1 -d: /etc/passwd); do crontab -u \$user -l 2>/dev/null; done | grep -v '^#' | head -20"

# Kernel hardening parameters — expected: 1 / 1 / 0 / 0
ssh {nickname} "sysctl net.ipv4.conf.all.rp_filter net.ipv4.tcp_syncookies net.ipv4.conf.all.accept_redirects net.ipv6.conf.all.accept_redirects"
```

## Lynis (Full System Scanner)

Lynis is a thorough security auditing tool — comprehensive but slow.
Reserve it for situations where something feels off rather than
running it on every routine check.

```bash
ssh {nickname} "sudo apt install -y lynis"
ssh {nickname} "sudo lynis audit system"
# Detailed results saved to: /var/log/lynis.log on the server
```

## Typical Issues and Remedies

| Issue Found | Recommended Fix |
|-------------|-----------------|
| `PermitRootLogin yes` | `sudo mkdir -p /etc/ssh/sshd_config.d && echo "PermitRootLogin no" | sudo tee /etc/ssh/sshd_config.d/99-hardening.conf && (sudo systemctl restart ssh || sudo systemctl restart sshd)` |
| `PasswordAuthentication yes` | `sudo mkdir -p /etc/ssh/sshd_config.d && echo "PasswordAuthentication no" | sudo tee -a /etc/ssh/sshd_config.d/99-hardening.conf && (sudo systemctl restart ssh || sudo systemctl restart sshd)` |
| UFW showing inactive | `sudo ufw allow ssh && sudo ufw --force enable` |
| fail2ban not installed | Follow `SKILL.md` Step 14R-3 / 14L-6 |
| Kernel hardening missing | Follow `SKILL.md` Step 10 |
| Expired SSL certificate | `sudo certbot renew` |
| Hundreds of "Failed password" log entries | Brute-force attempts in progress — fail2ban handles these automatically; if not installed, deploy it immediately |

⚠ Before executing any SSH-restart commands on a server where you
have not yet confirmed key-based access, **stop and read `SKILL.md`
Step 14 first**. Restarting sshd with `PasswordAuthentication no`
while you still depend on password login will lock you out.

## Common Error Messages

| Error Message | Root Cause | Resolution |
|---------------|-----------|------------|
| `Permission denied (publickey)` | Incorrect key, wrong file path, or bad permissions | Verify `~/.ssh/authorized_keys` ownership (700 on directory, 600 on file) |
| `Connection refused` | SSH service not running, incorrect port, or firewall blocking SSH | `sudo systemctl status ssh || sudo systemctl status sshd`; verify port; `sudo ufw status` |
| `Host key verification failed` | Server was reinstalled (host key changed) | `ssh-keygen -R {SERVER_IP}` then reconnect |
| `Connection timed out` | Incorrect IP, firewall blocking, or network path broken | Confirm IP address, check `sudo ufw status`, try from a different network |
