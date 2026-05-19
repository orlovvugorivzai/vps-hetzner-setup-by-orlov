#!/usr/bin/env bash
# vps-hetzner-setup-by-orlov — universal installer
# Deploys to Claude Code skills + optionally copies AGENTS.md for Codex

set -euo pipefail

SKILL_ID="vps-hetzner-setup-by-orlov"
CLAUDE_DIR="${HOME}/.claude/skills/${SKILL_ID}"
SOURCE_URL="https://raw.githubusercontent.com/orlovvugorivzai/vps-hetzner-setup-by-orlov/main"

fmt() { printf '\033[%sm%s\033[0m' "$1" "$2"; }
ok() { fmt '0;32' "$1"; }
notice() { fmt '0;33' "$1"; }
fail() { fmt '0;31' "$1"; }

print_info() { echo "$(ok '==>') $1"; }
print_alert() { echo "$(notice 'warn:') $1"; }
print_fail() { echo "$(fail 'error:') $1" >&2; }

# Detect whether running from a cloned repo or piped via curl
if [[ -d "$(dirname "${BASH_SOURCE[0]:-$0}")/${SKILL_ID}" ]]; then
    SRC_PATH="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)/${SKILL_ID}"
    DEPLOY_MODE="local"
else
    DEPLOY_MODE="remote"
fi

SKILL_FILES=(
    "SKILL.md"
    "AGENTS.md"
    "INSTRUCTIONS.md"
)

REF_FILES=(
    "optional-software.md"
    "security-audit.md"
    "workflow.md"
    "lockdown.md"
)

# --- Claude Code deployment ---
print_info "Deploying ${SKILL_ID} to Claude Code (${CLAUDE_DIR})"

if [[ -d "${CLAUDE_DIR}" ]]; then
    print_alert "Previous installation found — replacing"
    rm -rf "${CLAUDE_DIR}"
fi

mkdir -p "${CLAUDE_DIR}/references"

if [[ "${DEPLOY_MODE}" == "local" ]]; then
    for sf in "${SKILL_FILES[@]}"; do
        [[ -f "${SRC_PATH}/${sf}" ]] && cp "${SRC_PATH}/${sf}" "${CLAUDE_DIR}/${sf}"
    done
    for ref in "${REF_FILES[@]}"; do
        cp "${SRC_PATH}/references/${ref}" "${CLAUDE_DIR}/references/${ref}"
    done
else
    if ! command -v curl >/dev/null 2>&1; then
        print_fail "curl is required for remote deployment"
        exit 1
    fi
    print_info "Downloading skill files from GitHub"
    for sf in "${SKILL_FILES[@]}"; do
        curl -fsSL "${SOURCE_URL}/${SKILL_ID}/${sf}" -o "${CLAUDE_DIR}/${sf}" 2>/dev/null || true
    done
    for ref in "${REF_FILES[@]}"; do
        curl -fsSL "${SOURCE_URL}/${SKILL_ID}/references/${ref}" -o "${CLAUDE_DIR}/references/${ref}"
    done
fi

if [[ ! -s "${CLAUDE_DIR}/SKILL.md" ]]; then
    print_fail "Deployment failed — SKILL.md is empty or missing at ${CLAUDE_DIR}"
    exit 1
fi

print_info "$(ok '✓') Claude Code — deployed"

# --- Summary ---
echo
print_info "$(ok 'Done.') Skill installed successfully"
echo
echo "Supported AI assistants:"
echo "  • Claude Code  — auto-triggers from ~/.claude/skills/"
echo "  • OpenAI Codex — copy AGENTS.md to your project root"
echo "  • Antigravity  — point to the skill folder in chat"
echo "  • Any other AI — share INSTRUCTIONS.md in chat"
echo
echo "What to do next:"
echo "  1. Restart your AI assistant (or start a new session)"
echo "  2. Describe a VPS-related task — the skill activates automatically"
echo "     Example: \"Just bought a VPS at Hetzner, here's the email — secure it\""
