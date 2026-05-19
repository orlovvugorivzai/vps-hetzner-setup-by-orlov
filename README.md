# vps-hetzner-setup-by-orlov

A **universal** VPS hardening skill that works with any AI coding assistant —
Claude Code, OpenAI Codex, Google Antigravity, Cursor, Windsurf, and others.

Automates the complete security setup of a fresh Linux server, from raw
hosting provider credentials to a fully locked-down, production-grade machine.

Built for the community of [Andriy Orlov's Telegram channel](https://t.me/volroyirdna).

[Українська](README.UA.md)

## 🔄 Universal Compatibility

This skill is not locked to a single AI assistant. It works everywhere:

| AI Assistant | Integration Method | Auto-triggers? |
|-------------|-------------------|----------------|
| **Claude Code** | `install.sh` → deploys to `~/.claude/skills/` | ✅ Yes |
| **OpenAI Codex** | Copy `AGENTS.md` to your project root | ✅ Yes |
| **Google Antigravity** | Open or reference the skill folder in chat | Manual |
| **Cursor / Windsurf** | Add skill folder to project or paste `INSTRUCTIONS.md` | Manual |
| **Any other AI** | Share `INSTRUCTIONS.md` content in chat | Manual |

## The Problem It Solves

Setting up a VPS for the first time is intimidating. Most online guides
tell beginners to disable password login and root access **early in
the process** — before the user has confirmed their SSH key actually
works. One typo in `authorized_keys` and you're permanently locked
out of your own server.

This skill takes a different approach: **root and password access are
disabled only at the very last step**, after the user has successfully
connected using their SSH key from their own machine. Accidental
self-lockout is physically impossible.

## What It Does

Walks you through 14 steps — from the welcome email to a hardened,
production-ready server:

- SSH key pair generation on your local machine **first**
- Root login with forced password change handling
- Full system upgrade in noninteractive mode (no kernel/grub prompts)
- Non-root user provisioning with sudo access
- SSH public key deployment
- **Login verification checkpoint (mandatory — prevents lockout)**
- UFW firewall with default-deny policy
- Kernel hardening via sysctl parameters
- Time synchronisation + essential packages (chrony, curl, wget, git)
- Local `~/.ssh/config` shortcut for `ssh {nickname}`
- Pre-lockdown security audit
- **Credentials guide file generation**
- fail2ban + SSH lockdown (PermitRootLogin no, PasswordAuthentication no)
- Post-lockdown connectivity confirmation

## Platform Support

- **Server side**: Debian / Ubuntu (hardening commands)
- **Client side**: macOS, Linux, or Windows 10/11 (PowerShell with
  built-in OpenSSH client)

## Working Modes

- **Remote** — AI assistant runs on your laptop, configures the server
  over SSH. This is the default mode.
- **Local** — AI assistant runs on the server itself. SSH key creation
  is deferred until you set up a key on your laptop, upload the `.pub`
  file, and only then the lockdown is applied.

## Security Audit

The skill includes a standalone audit reference (`references/security-audit.md`)
with three depth levels:

- **Quick** (~30s): SSH lockdown status, open ports, failed login
  count, firewall, fail2ban
- **Standard** (~2min): Lynis, log analysis, pending updates, kernel
- **Deep** (~5min): rkhunter, file integrity, IDS, full system scan

## Additional Software

`references/optional-software.md` covers common post-hardening tools:
Docker + Compose, Node.js (nvm), Python venv, Nginx + reverse proxy,
Certbot/Let's Encrypt, PM2, swap configuration.

## Installation

### One command (Claude Code)

```bash
curl -fsSL https://raw.githubusercontent.com/orlovvugorivzai/vps-hetzner-setup-by-orlov/main/install.sh | bash
```

### From source (all platforms)

```bash
git clone https://github.com/orlovvugorivzai/vps-hetzner-setup-by-orlov.git
cd vps-hetzner-setup-by-orlov
./install.sh
```

### Manual setup for other AI assistants

If you don't use Claude Code, you can use this skill manually:

1. Clone the repository (or download it)
2. **For Codex**: copy `vps-hetzner-setup-by-orlov/AGENTS.md` to your project root
3. **For any AI**: open `vps-hetzner-setup-by-orlov/INSTRUCTIONS.md` and share it with your assistant

## How to Use

After installation, simply describe your situation to your AI assistant:

- "Купив впску на Hetzner, ось дані — захисти її"
- "Just bought a VPS, here's the email — secure it"
- "Перевір безпеку мого сервера `prod1`, в логах багато невдалих SSH-спроб"

The AI will pick up the instructions and guide you through every step.

## Project Structure

```
vps-hetzner-setup-by-orlov/
├── SKILL.md              # Claude Code skill manifest
├── AGENTS.md             # OpenAI Codex agent file
├── INSTRUCTIONS.md       # Universal instructions (any AI)
└── references/
    ├── workflow.md        # Steps 1–13
    ├── lockdown.md        # Step 14 (deferred lockdown)
    ├── security-audit.md  # Server audit (3 levels)
    └── optional-software.md  # Docker, Nginx, Node.js, etc.
```

## License

MIT — see [LICENSE](LICENSE).
