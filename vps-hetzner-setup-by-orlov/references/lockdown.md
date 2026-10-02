# Step 14: Deferred Lockdown + Credentials Guide

This is the concluding and **safety-critical** step of the entire
procedure. Do NOT begin this step until Steps 1–13 from
`references/workflow.md` are fully completed AND Step 6 (login
verification) has passed successfully.

## Table of Contents

- [Remote Mode (14R-1 to 14R-5)](#remote-mode)
- [Local Mode (14L-1 to 14L-8)](#local-mode)
- [Credentials Guide Template](#credentials-guide-template)
- [Final Summary](#final-summary)

---

This step produces a comprehensive credentials guide with all access
details and commands, then finalises SSH key authentication and
permanently disables password-based login.

## Remote Mode

### 14R-1: Create credentials guide on the local machine

Use the **Write tool** to save `~/vps-{nickname}-guide.md` on the
user's local computer. Use the **Credentials Guide Template** (below),
replacing all `{variables}` with the real values gathered during setup.

Inform the user: **Credentials guide saved to `~/vps-{nickname}-guide.md` —
all passwords, access details, and frequently used commands in one place.**

### 14R-2: Pre-lockdown access verification

Confirm SSH key access is working **before** applying the lockdown:

```bash
ssh {nickname} "echo 'SSH key access OK'"
```

Expected output: `SSH key access OK`. If this fails, **stop immediately**
— return to Step 6 and resolve the key-based login issue first.

### 14R-3: Deploy fail2ban

```bash
ssh {nickname} 'sudo apt install -y fail2ban && sudo tee /etc/fail2ban/jail.local << JAILEOF
[DEFAULT]
ignoreip = 127.0.0.1/8 ::1 10.0.0.0/8 172.16.0.0/12 192.168.0.0/16
bantime = 1h
findtime = 10m
maxretry = 5

[sshd]
enabled = true
port = ssh
filter = sshd
backend = systemd
maxretry = 3
bantime = 24h
JAILEOF
sudo systemctl enable fail2ban && sudo systemctl restart fail2ban'
```

### 14R-4: Apply SSH lockdown

```bash
ssh {nickname} 'sudo mkdir -p /etc/ssh/sshd_config.d && sudo tee /etc/ssh/sshd_config.d/99-hardening.conf << SSHEOF
PermitRootLogin no
PasswordAuthentication no
PubkeyAuthentication yes
SSHEOF
sudo sed -i "s/^#\?PermitRootLogin.*/PermitRootLogin no/" /etc/ssh/sshd_config && sudo sed -i "s/^#\?PasswordAuthentication.*/PasswordAuthentication no/" /etc/ssh/sshd_config && (sudo systemctl restart ssh || sudo systemctl restart sshd)'
```

### 14R-5: Validate lockdown + connectivity

```bash
ssh {nickname} "grep -E 'PermitRootLogin|PasswordAuthentication' /etc/ssh/sshd_config /etc/ssh/sshd_config.d/*.conf 2>/dev/null && sudo systemctl status fail2ban --no-pager -l && echo 'Lockdown OK'"
```

Expected: `PermitRootLogin no`, `PasswordAuthentication no`, fail2ban
showing active status, and the final `Lockdown OK` message. If the
`ssh {nickname}` command itself fails after applying lockdown, it means
the SSH key was never actually functional during setup — use the
hosting provider's web console (KVM/VNC) to revert the lockdown
configuration and troubleshoot.

## Local Mode

In Local mode, Claude Code is running directly on the server. SSH
lockdown was skipped (Step 7), so password authentication is still
enabled at this point. The sequence is crucial: the user must create
a key pair on their laptop, install the public key on the server,
and confirm that `ssh {nickname}` connects successfully **before**
any lockdown is applied.

### 14L-1: Create credentials guide on the server

Use the **Write tool** to save `/home/{username}/vps-guide.md`
on the server. Use the **Credentials Guide Template** below,
replacing all `{variables}` with actual values.

### 14L-2: User downloads the guide via SCP

Instruct the user:

```
The credentials guide is ready. Download it to your computer.
Open a NEW terminal window on your laptop:
- macOS: Terminal.app or iTerm
- Linux: any terminal emulator
- Windows: PowerShell or Windows Terminal

Then run:

scp {username}@{SERVER_IP}:~/vps-guide.md ./

Password: {sudo_password}

The file will appear in your current directory. Open it — all passwords
and instructions are inside.
```

**Alternative:** if SCP doesn't work (e.g., Windows without OpenSSH
or network issues), display the full guide content directly in chat
and ask the user to save it into a file manually.

### 14L-3: User creates SSH key pair on their laptop

Instruct the user:

```
Now create an SSH key pair on your computer. Two options:

Option A: Follow the "SSH Key Setup" section in the downloaded guide.

Option B (automated): Install Claude Code on your laptop
  (https://claude.ai/download) and pass it the vps-guide.md file —
  it will execute the "Instructions for Claude Code" section automatically.

After creating the key, send the public key to the server (next step).
```

### 14L-4: User uploads the public key via SCP

Instruct the user:

```
Upload the public key to the server (from your laptop terminal):

scp ~/.ssh/{nickname}_key.pub {username}@{SERVER_IP}:~/

Password: {sudo_password}
```

Wait for the user to confirm the upload succeeded before continuing.

### 14L-5: Install key + validate (on the server)

```bash
mkdir -p /home/{username}/.ssh
cat /home/{username}/{nickname}_key.pub >> /home/{username}/.ssh/authorized_keys
chmod 700 /home/{username}/.ssh
chmod 600 /home/{username}/.ssh/authorized_keys
chown -R {username}:{username} /home/{username}/.ssh
rm -f /home/{username}/{nickname}_key.pub
```

Instruct the user to verify from their laptop:

```
Test the connection from your laptop:
ssh -i ~/.ssh/{nickname}_key {username}@{SERVER_IP}

It should connect without asking for a password.
```

⚠ **Wait for the user to confirm key-based login works before
proceeding to lockdown.**

### 14L-6: Apply lockdown — fail2ban + SSH hardening

**Only after the user has confirmed key-based login is working.**

Deploy fail2ban:

```bash
sudo apt install -y fail2ban
sudo tee /etc/fail2ban/jail.local << 'EOF'
[DEFAULT]
ignoreip = 127.0.0.1/8 ::1 10.0.0.0/8 172.16.0.0/12 192.168.0.0/16
bantime = 1h
findtime = 10m
maxretry = 5

[sshd]
enabled = true
port = ssh
filter = sshd
backend = systemd
maxretry = 3
bantime = 24h
EOF
sudo systemctl enable fail2ban
sudo systemctl restart fail2ban
```

Disable root and password access:

```bash
sudo mkdir -p /etc/ssh/sshd_config.d
sudo tee /etc/ssh/sshd_config.d/99-hardening.conf << 'EOF'
PermitRootLogin no
PasswordAuthentication no
PubkeyAuthentication yes
EOF
sudo sed -i 's/^#\?PermitRootLogin.*/PermitRootLogin no/' /etc/ssh/sshd_config
sudo sed -i 's/^#\?PasswordAuthentication.*/PasswordAuthentication no/' /etc/ssh/sshd_config
sudo systemctl restart ssh || sudo systemctl restart sshd
```

Validate on the server:

```bash
grep -E "PermitRootLogin|PasswordAuthentication" /etc/ssh/sshd_config /etc/ssh/sshd_config.d/*.conf 2>/dev/null
sudo systemctl status fail2ban --no-pager
```

Expected: `PermitRootLogin no`, `PasswordAuthentication no`, fail2ban
showing active status.

Ask the user to confirm SSH still works from their laptop:

```
Confirm that SSH key access still works:
ssh {nickname}
If it connects — setup is complete.
```

### 14L-7: User sets up `~/.ssh/config` on the laptop

Instruct the user:

```
Final step. Add this block to ~/.ssh/config on your laptop:

Host {nickname}
    HostName {SERVER_IP}
    User {username}
    IdentityFile ~/.ssh/{nickname}_key
    IdentitiesOnly yes

Now connect with: ssh {nickname}
```

### 14L-8: Remove credentials guide from the server

```bash
rm -f /home/{username}/vps-guide.md
```

Inform the user: **Credentials guide has been deleted from the server.
Make sure you have a copy saved on your computer.**

---

## Credentials Guide Template

Generate this file using the **Write tool**, replacing all
`{variables}` with the actual values.

~~~markdown
# Server Credentials — {nickname}

Generated: {current_date}

## 1. Connection Details

| Parameter | Value |
|-----------|-------|
| IP Address | `{SERVER_IP}` |
| Username | `{username}` |
| sudo password | `{sudo_password}` |
| SSH key path | `~/.ssh/{nickname}_key` |
| Quick connect | `ssh {nickname}` |

## 2. SSH Key Setup (on your laptop)

If you haven't created an SSH key yet, follow the instructions for
your operating system below.

### macOS / Linux

```bash
# Generate the key pair
ssh-keygen -t ed25519 -C "{username}@{nickname}" -f ~/.ssh/{nickname}_key -N ""

# Upload the public key to the server
scp ~/.ssh/{nickname}_key.pub {username}@{SERVER_IP}:~/

# Set correct permissions
chmod 600 ~/.ssh/{nickname}_key

# Add connection shortcut to ~/.ssh/config
cat >> ~/.ssh/config << 'SSHEOF'

Host {nickname}
    HostName {SERVER_IP}
    User {username}
    IdentityFile ~/.ssh/{nickname}_key
    IdentitiesOnly yes
SSHEOF

# Test the connection
ssh {nickname}
```

### Windows (PowerShell)

```powershell
# Generate the key pair
ssh-keygen -t ed25519 -C "{username}@{nickname}" -f $HOME\.ssh\{nickname}_key -N '""'

# Upload the public key to the server
scp $HOME\.ssh\{nickname}_key.pub {username}@{SERVER_IP}:~/

# Add connection shortcut to ~/.ssh/config
Add-Content $HOME\.ssh\config @"

Host {nickname}
    HostName {SERVER_IP}
    User {username}
    IdentityFile ~/.ssh/{nickname}_key
    IdentitiesOnly yes
"@

# Test the connection
ssh {nickname}
```

Note: `chmod` is not needed on Windows. SSH uses Windows file ACLs
for permission management.

## 3. Everyday Commands

```bash
ssh {nickname}                 # connect to server
ssh {nickname} "uptime"        # run a quick check
ssh {nickname} "sudo apt update && sudo apt upgrade -y"   # system update
sudo ufw status                # firewall status (run on server)
sudo systemctl status fail2ban # fail2ban status (run on server)
```

## 4. Security Configuration

| Setting | Status |
|---------|--------|
| Root login | Disabled |
| Password login | Disabled |
| UFW firewall | Active (SSH, 80, 443) |
| fail2ban | Active (3 attempts → 24h ban) |
| Kernel hardening | Applied (sysctl IPv4 + IPv6) |
| Timezone & Sync | Europe/Kyiv (`chrony` active) |
| Security updates | Automatic (`unattended-upgrades`, security only) |
| Off-site backups | Rclone Google Drive recipe (see `optional-software.md`) |

## 5. Troubleshooting

| Issue | Solution |
|-------|----------|
| Permission denied (publickey) | Verify key path and permissions: `ls -la ~/.ssh/{nickname}_key` |
| Host key verification failed | Reset host key: `ssh-keygen -R {SERVER_IP}` then reconnect |
| Connection refused | Check SSH status: `sudo systemctl status ssh || sudo systemctl status sshd` (use provider's web console) |
| sudo asks for password each time | Expected behaviour — use the password from this guide |
| Locked out after applying lockdown | Access via hosting provider's web console (KVM/VNC), revert `/etc/ssh/sshd_config.d/99-hardening.conf` and `/etc/ssh/sshd_config`, restart SSH (`sudo systemctl restart ssh || sudo systemctl restart sshd`) |

## 6. Automated Setup via Claude Code (for Local-mode follow-up)

This section is intended for users who install Claude Code on their
laptop after a Local-mode setup and want the SSH key creation and
final lockdown to run automatically. Copy everything below and
paste it to Claude Code on the laptop.

---

**TASK: Create an SSH key, deploy it to the VPS, and finalise
SSH-key-only access.**

Server details:
- SERVER_IP: {SERVER_IP}
- USERNAME: {username}
- PASSWORD: {sudo_password}
- NICKNAME: {nickname}

Steps:

**Part A: Install sshpass (for non-interactive password
forwarding).**

1. Detect the OS and install sshpass:
   - macOS: `brew install hudochenkov/sshpass/sshpass`
   - Linux (Debian/Ubuntu): `sudo apt install -y sshpass`

**Part B: Create and deploy the SSH key.**

2. Generate the key: `ssh-keygen -t ed25519 -C "{username}@{nickname}" -f ~/.ssh/{nickname}_key -N ""`
3. Install on the server:
   ```
   sshpass -p '{sudo_password}' ssh-copy-id -i ~/.ssh/{nickname}_key.pub -o StrictHostKeyChecking=accept-new {username}@{SERVER_IP}
   ```
4. Verify key-based login works **without a password**:
   ```
   ssh -i ~/.ssh/{nickname}_key {username}@{SERVER_IP} "echo 'SSH key OK'"
   ```
5. Add SSH config shortcut:
   ```
   cat >> ~/.ssh/config << 'EOF'

   Host {nickname}
       HostName {SERVER_IP}
       User {username}
       IdentityFile ~/.ssh/{nickname}_key
       IdentitiesOnly yes
   EOF
   ```
6. Test via the alias: `ssh {nickname} "echo 'Config OK'"`

**Part C: Final server lockdown (fail2ban + password lockout).**

7. Install fail2ban:
   ```
   ssh {nickname} 'sudo apt install -y fail2ban && sudo tee /etc/fail2ban/jail.local << JAILEOF
   [DEFAULT]
   ignoreip = 127.0.0.1/8 ::1 10.0.0.0/8 172.16.0.0/12 192.168.0.0/16
   bantime = 1h
   findtime = 10m
   maxretry = 5

   [sshd]
   enabled = true
   port = ssh
   filter = sshd
   backend = systemd
   maxretry = 3
   bantime = 24h
   JAILEOF
   sudo systemctl enable fail2ban && sudo systemctl restart fail2ban'
   ```
8. Disable password and root login:
   ```
   ssh {nickname} 'sudo mkdir -p /etc/ssh/sshd_config.d && sudo tee /etc/ssh/sshd_config.d/99-hardening.conf << SSHEOF
PermitRootLogin no
PasswordAuthentication no
PubkeyAuthentication yes
SSHEOF
   sudo sed -i "s/^#\?PermitRootLogin.*/PermitRootLogin no/" /etc/ssh/sshd_config && sudo sed -i "s/^#\?PasswordAuthentication.*/PasswordAuthentication no/" /etc/ssh/sshd_config && (sudo systemctl restart ssh || sudo systemctl restart sshd)'
   ```
9. Verify everything works after lockdown:
   ```
   ssh {nickname} "grep -E 'PermitRootLogin|PasswordAuthentication' /etc/ssh/sshd_config /etc/ssh/sshd_config.d/*.conf 2>/dev/null && sudo systemctl status fail2ban --no-pager && echo 'Server fully secured'"
   ```
10. Inform the user: "Done. SSH key configured, fail2ban deployed,
    password login disabled. Connect with: `ssh {nickname}`."
~~~

---

## Final Summary

Display this summary to the user upon completion:

```
Server hardening complete.

Connection:
   Command:     ssh {nickname}
   IP:          {SERVER_IP}
   User:        {username}
   SSH key:     ~/.ssh/{nickname}_key
   sudo password: {sudo_password}

Security status:
   Root login disabled
   Password login disabled
   UFW firewall active (SSH, 80, 443)
   fail2ban running (3 attempts → 24h ban)
   Kernel hardened (sysctl IPv4 + IPv6)
   Timezone set to Europe/Kyiv + chrony active
   Auto-security updates active (unattended-upgrades)

Credentials guide: ~/vps-{nickname}-guide.md
   All passwords, commands, and instructions in one file.

What's next (optional):
   • Backups:  Rclone to Google Drive (see references/optional-software.md)
   • Docker:   see references/optional-software.md
   • Nginx:    see references/optional-software.md
   • Node.js:  see references/optional-software.md
   • SSL:      sudo apt install certbot python3-certbot-nginx
```
