#!/usr/bin/env bash
# Sets up the research tools for Claude Code and Codex on macOS and Linux.
# Safe to run again: it updates what is already there. It never signs in to a website.
set -uo pipefail
cd "$(dirname "$0")" || exit 1

agent_reach=https://github.com/Panniantong/Agent-Reach/releases/latest/download/agent-reach.zip
failed=()
step() {
  local title=$1
  shift
  printf '\n== %s\n' "$title"
  "$@" || { echo "FAILED: $title" >&2; failed+=("$title"); }
}

for tool in git node npm curl; do
  command -v "$tool" >/dev/null || { echo "$tool is missing. Install it first (Node.js 20.18.1 or newer: https://nodejs.org)." >&2; exit 1; }
done
node -e 'const [a,b,c]=process.versions.node.split(".").map(Number);process.exit(a>20||a===20&&(b>18||b===18&&c>=1)?0:1)' ||
  { echo "Node.js $(node --version) is too old. OpenCLI needs 20.18.1 or newer." >&2; exit 1; }

export PATH="$HOME/.local/bin:$PATH"
if ! command -v uv >/dev/null; then
  step 'uv' sh -c 'curl -LsSf https://astral.sh/uv/install.sh | sh'
fi

# Agent Reach speaks Chinese unless it is told otherwise.
export AGENT_REACH_LANG=en
case "${SHELL:-}" in */zsh) rc="$HOME/.zshrc" ;; *) rc="$HOME/.bashrc" ;; esac
grep -qs AGENT_REACH_LANG "$rc" || echo 'export AGENT_REACH_LANG=en' >>"$rc"
# Last30Days would otherwise offer to star its repository with your GitHub login.
grep -qs LAST30DAYS_NO_STAR_PROMPT "$rc" || echo 'export LAST30DAYS_NO_STAR_PROMPT=1' >>"$rc"

# Last30Days needs 3.12 or newer. uv keeps it apart from any Python you already have.
step 'Python 3.12 for Last30Days' uv python install 3.12
step 'OpenCLI' npm install -g @jackwener/opencli

if command -v agent-reach >/dev/null; then
  step 'Agent Reach (update)' agent-reach update
else
  # Not from PyPI: the package of that name there is somebody else's.
  step 'Agent Reach' uv tool install "$agent_reach"
fi
step 'Agent Reach channels without a login' agent-reach setup --text

# Only the skills for reading. The others write or repair site adapters.
step 'OpenCLI skills' npx -y skills add jackwener/opencli -g -a claude-code -a codex -s opencli-usage -s opencli-browser -y
step 'Last30Days skill' npx -y skills add mvanhorn/last30days-skill -g -a claude-code -a codex -y

copy_skill() {
  local root
  for root in "$HOME/.claude/skills" "$HOME/.agents/skills"; do
    mkdir -p "$root/internet-research" && cp skills/internet-research/SKILL.md "$root/internet-research/SKILL.md" || return 1
    echo "  $root/internet-research"
  done
}
step 'internet-research skill' copy_skill

if [ ${#failed[@]} -gt 0 ]; then
  printf '\nNot finished. These steps failed: %s\n' "${failed[*]}" >&2
  exit 1
fi
printf '\nDone. Restart Claude Code and Codex, then run: node check.mjs\n'
