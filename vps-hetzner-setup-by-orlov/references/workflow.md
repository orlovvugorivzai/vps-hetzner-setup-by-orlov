# Server Hardening Workflow — Steps 1 through 13

These steps form the main body of the hardening process, beginning
after Step 0 (mode and OS identification) from `SKILL.md`. Note that
Steps 7 and 9 are **intentionally deferred** — the actual lockdown
is performed later in `references/lockdown.md` (Step 14).

All commands below assume **Remote mode** (executed over SSH from
the user's local machine). For **Local mode** variations, consult
the "Working Modes" table in `SKILL.md`.

## Step 1: Create SSH Key Pair (Remote mode only — on LOCAL machine)

Execute on the **user's LOCAL machine** BEFORE establishing any
connection to the server. Select the appropriate variant based on
the OS detected in Step 0.

### macOS / Linux

```bash
ssh-keygen -t ed25519 -C "{username}@{nickname}" -f ~/.ssh/{nickname}_key -N ""
cat ~/.ssh/{nickname}_key.pub
```

### Windows (PowerShell)

The OpenSSH client is bundled with Windows 10 (build 1809+) and
Windows 11 by default. If `ssh-keygen` is unavailable, enable it
via *Settings → Apps → Optional features → OpenSSH Client*.

```powershell
if (!(Test-Path "$HOME\.ssh")) { New-Item -ItemType Directory -Path "$HOME\.ssh" | Out-Null }
ssh-keygen -t ed25519 -C "{username}@{nickname}" -f $HOME\.ssh\{nickname}_key -N '""'
Get-Content $HOME\.ssh\{nickname}_key.pub
```

The literal `'""'` syntax is required because PowerShell otherwise
interprets the empty string as no argument at all.

In **Local mode**, this step is skipped entirely — the user will
create their key pair on the laptop during Step 14.

## Step 2: Connect to the Server as Root (Remote mode only)

```bash
ssh root@{SERVER_IP}
```

### Dealing with mandatory password reset

Some hosting providers enforce a password change upon first login.
Typical indicators:
- Message: "You are required to change your password immediately"
- Prompt sequence: "Current password:" → "New password:"
- Warning: "Your password has expired"

When this occurs:

1. Type the current (provider-issued) password.
2. Set a new strong temporary password (this is interim — SSH keys
   will replace password-based access).
3. The connection may drop — this is normal. Reconnect using the
   new password.

**A disconnection after the password reset is expected behaviour.**
Simply reconnect:

```bash
ssh root@{SERVER_IP}
```

In **Local mode**, you are already on the server. If the current
session is not running as root, escalate:

```bash
sudo su -
```

## Step 3: Full System Upgrade (as root on the server)

The `DEBIAN_FRONTEND=noninteractive` and `NEEDRESTART_MODE=a` flags
ensure the upgrade process doesn't stall waiting for user input on
kernel or grub configuration dialogs.

```bash
apt update && DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=a apt upgrade -y && apt autoremove -y
[ -f /var/run/reboot-required ] && echo "Notice: System reboot required (kernel updated)"
```

## Step 4: Provision Non-Root User

```bash
useradd -m -s /bin/bash {username}
echo "{username}:{GENERATE_STRONG_PASSWORD}" | chpasswd
usermod -aG sudo {username}
```

Create a strong random password (e.g., `openssl rand -base64 24`).
**Show it to the user exactly once** — they will need it for `sudo`
commands. Then verify the user setup:

```bash
# Confirm group membership
groups {username}
```

## Step 5: Deploy SSH Public Key (Remote mode only)

```bash
mkdir -p /home/{username}/.ssh
echo "{PUBLIC_KEY_CONTENT}" > /home/{username}/.ssh/authorized_keys
chmod 700 /home/{username}/.ssh
chmod 600 /home/{username}/.ssh/authorized_keys
chown -R {username}:{username} /home/{username}/.ssh
```

In **Local mode**, skip this — no key exists yet. The key will be
uploaded to the server during Step 14 after the user generates one
on their laptop.

## Step 6: VERIFY New User Login — MANDATORY CHECKPOINT

⚠ **Proceeding without a successful verification is strictly
prohibited.**

### Remote Mode

Open a **separate** terminal session (keep the root connection
active as a safety net in case something needs to be fixed):

```bash
ssh -i ~/.ssh/{nickname}_key {username}@{SERVER_IP}
```

Confirm sudo privileges:

```bash
sudo whoami
# Expected output: root
```

### Local Mode

Switch to the newly created user and test sudo:

```bash
su - {username}
sudo whoami
# Expected output: root
```

### What to do if the test fails

Do **not** continue to lockdown. Troubleshoot the issue:

```bash
# As root on the server:
ls -la /home/{username}/.ssh/
cat /home/{username}/.ssh/authorized_keys
# Repair ownership and permissions:
chown -R {username}:{username} /home/{username}/.ssh
chmod 700 /home/{username}/.ssh
chmod 600 /home/{username}/.ssh/authorized_keys
```

In Remote mode, additionally verify that the public key on the
server corresponds to the private key on the laptop:

```bash
ssh-keygen -y -f ~/.ssh/{nickname}_key
# Compare this output to the authorized_keys content on the server
```

## Step 7: SSH Lockdown — INTENTIONALLY DEFERRED

**Both modes: DO NOT execute now.** SSH hardening (`PermitRootLogin no`,
`PasswordAuthentication no`) is performed exclusively in Step 14, after
the user has fully confirmed that key-based access is operational.
This deliberate deferral is the primary safety mechanism of this
skill — it makes the classic beginner lockout scenario impossible.

## Step 8: Firewall Configuration (UFW)

```bash
sudo apt install -y ufw
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw allow ssh
sudo ufw allow 80/tcp
sudo ufw allow 443/tcp
sudo ufw --force enable
sudo ufw status
```

Only open additional ports when the user explicitly requests them
(e.g., for a custom application). The default-deny policy with
explicit service allowances keeps the attack surface minimal.

## Step 9: fail2ban — INTENTIONALLY DEFERRED

**DO NOT install yet.** fail2ban is deployed in Step 14 alongside
the SSH lockdown, ensuring the user maintains full access during
the setup process.

## Step 10: Kernel Security Parameters

```bash
sudo tee /etc/sysctl.d/99-security.conf << 'EOF'
# IPv4 hardening
net.ipv4.conf.all.rp_filter = 1
net.ipv4.conf.default.rp_filter = 1
net.ipv4.conf.all.accept_redirects = 0
net.ipv4.conf.default.accept_redirects = 0
net.ipv4.conf.all.send_redirects = 0
net.ipv4.conf.default.send_redirects = 0
net.ipv4.tcp_syncookies = 1
net.ipv4.conf.all.log_martians = 1
net.ipv4.conf.default.log_martians = 1
net.ipv4.icmp_echo_ignore_broadcasts = 1
net.ipv4.conf.all.accept_source_route = 0
net.ipv4.conf.default.accept_source_route = 0

# IPv6 hardening
net.ipv6.conf.all.accept_redirects = 0
net.ipv6.conf.default.accept_redirects = 0
net.ipv6.conf.all.accept_ra = 0
net.ipv6.conf.default.accept_ra = 0
EOF
sudo sysctl -p /etc/sysctl.d/99-security.conf
```

## Step 11: Time Synchronisation + Essential Packages

```bash
sudo timedatectl set-timezone Europe/Kyiv
sudo apt install -y chrony curl wget git unzip net-tools unattended-upgrades
sudo systemctl enable chrony
```

`chrony` maintains accurate system time, and `timedatectl` ensures system logs align with `Europe/Kyiv` timezone (critical for log analysis and fail2ban timestamps).

### Automatic Security Updates & Weekly Maintenance (Tuesday 04:00 AM)

Configure `unattended-upgrades` to automatically apply security patches and clean up unused packages. Scheduled reboots (if a kernel update requires it) and full weekly upgrades run off-peak on **Tuesdays at 04:00 AM**:

```bash
sudo tee /etc/apt/apt.conf.d/50unattended-upgrades << 'EOF'
Unattended-Upgrade::Allowed-Origins {
    "${distro_id}:${distro_codename}-security";
};
Unattended-Upgrade::AutoFixInterruptedDpkg "true";
Unattended-Upgrade::Remove-Unused-Dependencies "true";
Unattended-Upgrade::Automatic-Reboot "true";
Unattended-Upgrade::Automatic-Reboot-Time "04:00";
EOF

sudo tee /etc/apt/apt.conf.d/20auto-upgrades << 'EOF'
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Unattended-Upgrade "1";
APT::Periodic::AutocleanInterval "7";
EOF

# Schedule weekly full maintenance window for Tuesdays at 04:00 AM
sudo tee /etc/cron.d/weekly-maintenance << 'EOF'
0 4 * * 2 root apt update && DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=a apt upgrade -y && apt autoremove -y && [ -f /var/run/reboot-required ] && /sbin/reboot
EOF
sudo chmod 644 /etc/cron.d/weekly-maintenance
```

## Step 12: Set Up Local SSH Config (Remote mode)

Execute on the user's **LOCAL machine**. Use the variant matching
the OS identified in Step 0.

### macOS / Linux

```bash
mkdir -p ~/.ssh && touch ~/.ssh/config && chmod 600 ~/.ssh/config
cat >> ~/.ssh/config << 'EOF'

Host {nickname}
    HostName {SERVER_IP}
    User {username}
    IdentityFile ~/.ssh/{nickname}_key
    IdentitiesOnly yes
EOF
```

### Windows (PowerShell)

```powershell
if (!(Test-Path "$HOME\.ssh")) { New-Item -ItemType Directory -Path "$HOME\.ssh" | Out-Null }
Add-Content "$HOME\.ssh\config" @"

Host {nickname}
    HostName {SERVER_IP}
    User {username}
    IdentityFile $HOME\.ssh\{nickname}_key
    IdentitiesOnly yes
"@
```

Inform the user: **From this point forward, connect using
`ssh {nickname}` — no password or IP address required.**

In **Local mode**, the user will configure this on their laptop
during Step 14 using the guide file's instructions.

## Step 13: Pre-Lockdown Security Check

### Remote Mode

```bash
ssh {nickname}
# Then on the server:
sudo ufw status
sudo sysctl net.ipv4.conf.all.rp_filter
```

Expected: `ssh {nickname}` connects with no password prompt, ufw
shows active status, `rp_filter = 1`.

### Local Mode

Execute directly on the server:

```bash
sudo ufw status
sudo sysctl net.ipv4.conf.all.rp_filter
```

SSH lockdown verification (`PermitRootLogin`, `PasswordAuthentication`)
is not performed at this stage — it would be premature since
lockdown hasn't been applied yet.

## Continue to Step 14 (Deferred Lockdown)

After completing Step 13, proceed to `references/lockdown.md` for
Step 14 — guide file creation, fail2ban deployment, and the final
SSH access lockdown.
