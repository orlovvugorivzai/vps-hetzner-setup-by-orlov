# VPS Hardening Instructions (Universal)

> This file can be used with **any AI coding assistant** — simply share
> it in chat or point the assistant to this directory. It contains the
> complete procedure for securing a fresh Linux server.

## Quick Start

Copy and paste one of these prompts to your AI assistant:

**Ukrainian:**
> Ось інструкції по налаштуванню VPS: [вкажіть шлях до цієї папки].
> Я купив сервер на Hetzner, ось дані: IP — ..., пароль — ...
> Проведи мене по всіх кроках.

**English:**
> Here are my VPS hardening instructions: [point to this folder].
> I just got a server at Hetzner, here are the credentials: IP — ..., password — ...
> Walk me through the setup.

## How It Works

The hardening procedure consists of 14 steps split across these files:

| File | Contents |
|------|----------|
| `SKILL.md` | Step 0 — mode detection, credential gathering, safety rules |
| `references/workflow.md` | Steps 1–13 — SSH key, user creation, firewall, kernel hardening |
| `references/lockdown.md` | Step 14 — credentials guide, fail2ban, SSH lockdown |
| `references/security-audit.md` | Standalone audit for existing servers (3 depth levels) |
| `references/optional-software.md` | Docker, Nginx, Node.js, Certbot, PM2, swap recipes |

## Safety Principle

The most important design choice: **root login and password access
are disabled ONLY at Step 14** — the very last step, after the user
has verified that SSH key login works. This makes accidental
self-lockout impossible.

## Compatibility

| AI Assistant | How to use |
|-------------|------------|
| **Claude Code** | Install via `install.sh` → auto-triggers from `~/.claude/skills/` |
| **OpenAI Codex** | Place this folder in your project root → reads `AGENTS.md` automatically |
| **Antigravity** | Point to this folder in chat or open any file from it |
| **Cursor / Windsurf / other** | Add this folder to your project or paste file contents into chat |

## Full Procedure Overview

```
1.  Generate SSH key on your laptop (Remote mode)
2.  Connect to server as root
3.  Full system upgrade (noninteractive)
4.  Create non-root user with sudo
5.  Deploy SSH public key to server
6.  ⚠ VERIFY new user login works (MANDATORY)
7.  [deferred to step 14]
8.  Configure UFW firewall
9.  [deferred to step 14]
10. Apply kernel security parameters (sysctl)
11. Set up time sync + essential packages
12. Configure local ~/.ssh/config alias
13. Pre-lockdown security check
14. Generate credentials guide + fail2ban + lock SSH
    ✅ Server hardened
```
