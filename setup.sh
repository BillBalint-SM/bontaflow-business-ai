#!/usr/bin/env bash
# Sets up the business vault system for the current user (Linux, macOS or WSL2 with systemd, Claude Code). Safe to run again.
# Usage: ./setup.sh --vault DIR [--remote GIT_URL] [--lang en|hu] [--agent NAME] [--agent-cmd CMD] [--no-timer] [--no-hook]
#   --agent: claude (default) or opencode; another name installs vault and timers and prints the manual steps.
#   --agent-cmd: one-shot agent command that reads a prompt on stdin, used by the daily brief (default: the agent's own).
#   --lang: language of the vault skeleton and the skill (default: en). Give it again on every rerun.
set -euo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
vault="" remote="" timer=1 hook=1 name=claude agent="" lang=en
while [ $# -gt 0 ]; do
  case "$1" in
    --vault) vault="${2:?--vault needs a folder}"; shift 2 ;;
    --remote) remote="${2:?--remote needs a git URL}"; shift 2 ;;
    --lang) lang="${2:?--lang needs en or hu}"; shift 2 ;;
    --agent) name="${2:?--agent needs a name}"; shift 2 ;;
    --agent-cmd) agent="${2:?--agent-cmd needs a command}"; shift 2 ;;
    --no-timer) timer=0; shift ;;
    --no-hook) hook=0; shift ;;
    -h|--help) sed -n 2,6p "$0"; exit 0 ;;
    *) echo "setup: unknown option $1" >&2; exit 2 ;;
  esac
done
[ -n "$vault" ] || { echo "setup: --vault DIR is required" >&2; exit 2; }
case "$lang" in en|hu) ;; *) echo "setup: --lang must be en or hu" >&2; exit 2 ;; esac
# Agent profiles: where the skill goes, which guard to install, and the brief's default command.
# An unknown agent gets no skill and no guard; its brief fails with a hint rather than running another agent.
case "$name" in
  claude) skill="$HOME/.claude/skills/business-vault" guard=claude brief='claude -p' ;;
  opencode) skill="$HOME/.claude/skills/business-vault" guard=claude brief='opencode run "$(cat)"' ;;
  *) skill="" guard="" brief="echo 'vault brief: no agent command set; run setup again with --agent-cmd' >&2; false" ;;
esac
custom="$agent"; agent="${agent:-$brief}"
# Other languages are overlays: the same files with translated text, copied over the English ones.
tr_dir="$here/template/$lang"; [ "$lang" = en ] && tr_dir="$here/template"
# Platform, detected once; it picks the scheduler. BUSINESS_AI_PLATFORM overrides detection (tests only).
platform="${BUSINESS_AI_PLATFORM:-}"
if [ -z "$platform" ]; then
  case "$(uname -s)" in
    Darwin) platform=macos ;;
    *) if grep -qi microsoft /proc/version 2>/dev/null; then platform=wsl; else platform=linux; fi ;;
  esac
fi
echo "platform: $platform"
# WSL needs systemd for the timers: refuse before anything is written. BUSINESS_AI_SYSTEMD=0|1 overrides (tests only).
if [ "$platform" = wsl ]; then
  sd="${BUSINESS_AI_SYSTEMD:-}"; [ -n "$sd" ] || { [ -d /run/systemd/system ] && sd=1 || sd=0; }
  if [ "$sd" != 1 ]; then
    cat >&2 <<'MSG'
setup: systemd is not running in this WSL distribution; the timers need it. Nothing was written.
Fix: add these lines to /etc/wsl.conf (create it if missing):
  [boot]
  systemd=true
Then, in Windows PowerShell, restart WSL:
  wsl --shutdown
Reopen your WSL terminal and run setup again.
MSG
    exit 1
  fi
fi
for c in git node; do command -v "$c" >/dev/null || { echo "setup: $c is missing" >&2; exit 1; }; done
# The scripts are TypeScript that Node runs directly: Node 22.18 or later (23.0 to 23.5 cannot).
node -e 'const [a, b] = process.versions.node.split(".").map(Number); process.exit(a > 23 || (a === 23 && b >= 6) || (a === 22 && b >= 18) ? 0 : 1)' \
  || { echo "setup: Node $(node --version) is too old; install Node 22.18 or later" >&2; exit 1; }
node_dir="$(dirname "$(command -v node)")"
# Refuse before anything is created or pushed. A linked skill belongs to another checkout: never write through it.
if [ -L "$skill" ] || [ -L "$skill/SKILL.md" ]; then echo "setup: $skill is a link; refusing to overwrite it" >&2; exit 1; fi
mkdir -p "$vault"; vault="$(cd "$vault" && pwd)"
# The timer runs without the login shell's PATH: put the agent's own folder on the brief service's PATH.
agent_bin=""
if [ -n "$skill$custom" ]; then
  agent_bin="$(command -v "${agent%% *}" || true)"
  [ -n "$agent_bin" ] || echo "setup: warning: '${agent%% *}' not found; the daily brief will fail until it is installed" >&2
fi
agent_dir="$(dirname "${agent_bin:-/usr/bin/x}")"
fill() { node "$here/lib/fill.ts" "$1" "$vault" "$agent" "$agent_dir" "$HOME/.local/bin" "$node_dir"; }

# 1. Vault: copy the skeleton into a new or empty folder; an existing vault (Home.md present) is kept as it is.
if [ -f "$vault/Home.md" ]; then
  echo "vault: $vault already set up, kept"
  # The sync runs the TypeScript link check; a vault made before it has only the Python one.
  if [ ! -f "$vault/.tools/check-links.ts" ]; then
    mkdir -p "$vault/.tools"; cp "$here/template/vault/.tools/check-links.ts" "$vault/.tools/"
    echo "vault: link check .tools/check-links.ts added (run it with: node .tools/check-links.ts)"
  fi
elif [ -n "$(ls -A "$vault")" ]; then
  echo "setup: $vault is not empty and has no Home.md; refusing to write into it" >&2; exit 1
else
  cp -r "$here/template/vault/." "$vault/"
  [ "$lang" = en ] || cp -r "$tr_dir/vault/." "$vault/"
  echo "vault: skeleton ($lang) copied to $vault"
fi
if [ ! -d "$vault/.git" ]; then
  git -C "$vault" init -q -b main
  git -C "$vault" add -A && git -C "$vault" commit -q -m "Start vault"
  echo "vault: git repo started"
fi
if [ -n "$remote" ]; then
  if cur=$(git -C "$vault" remote get-url origin 2>/dev/null); then
    [ "$cur" = "$remote" ] || { echo "setup: $vault already syncs to $cur; refusing to change it" >&2; exit 1; }
  else
    git -C "$vault" remote add origin "$remote"
  fi
  git -C "$vault" push -q -u origin main || { echo "setup: could not push to $remote (does it exist, empty, with your access?); fix it and run setup again" >&2; exit 1; }
  echo "vault: pushed to $remote"
fi

# 2. Agent skill. An earlier, different copy is kept as SKILL.md.bak.
if [ -n "$skill" ]; then
  mkdir -p "$skill"
  new="$(fill "$tr_dir/skill/SKILL.md")"
  if [ -f "$skill/SKILL.md" ] && [ "$(cat "$skill/SKILL.md")" != "$new" ]; then cp "$skill/SKILL.md" "$skill/SKILL.md.bak"; fi
  printf '%s\n' "$new" > "$skill/SKILL.md"; echo "skill: $skill/SKILL.md"
fi

# 3. Scripts and timers: 5-minute sync, daily brief at 07:00. systemd user units on Linux and WSL, launchd user
# agents on macOS.
bin="$HOME/.local/bin"; mkdir -p "$bin"
for b in vault-sync vault-brief vault-notify ship; do install -m 755 "$here/bin/$b" "$bin/$b"; done
if [ "$platform" = macos ]; then
  agents="$HOME/Library/LaunchAgents"; mkdir -p "$agents"; dom="gui/$(id -u)"
  for u in vault-sync vault-brief; do
    printf '%s\n' "$(fill "$here/launchd/$u.plist")" > "$agents/local.business-ai.$u.plist"
  done
  if [ "$timer" = 1 ] && command -v launchctl >/dev/null; then
    for u in vault-sync vault-brief; do
      # Replace a loaded copy: bootout is asynchronous, so retry bootstrap briefly until the old one is gone.
      launchctl bootout "$dom/local.business-ai.$u" 2>/dev/null || true
      n=0; until launchctl bootstrap "$dom" "$agents/local.business-ai.$u.plist"; do
        n=$((n + 1)); [ $n -lt 5 ] || { echo "setup: launchctl could not load $u" >&2; exit 1; }; sleep 1
      done
    done
    echo "timers: sync every 5 minutes, daily brief at 07:00 (launchd)"
  else
    echo "timers: not started; run: launchctl bootstrap $dom $agents/local.business-ai.vault-sync.plist (and vault-brief)"
  fi
else
  units="$HOME/.config/systemd/user"; mkdir -p "$units"
  for u in vault-sync vault-brief; do
    printf '%s\n' "$(fill "$here/systemd/$u.service")" > "$units/$u.service"
    cp "$here/systemd/$u.timer" "$units/"
  done
  if [ "$timer" = 1 ] && command -v systemctl >/dev/null; then
    systemctl --user daemon-reload && systemctl --user enable --now vault-sync.timer vault-brief.timer \
      && echo "timers: sync every 5 minutes, daily brief at 07:00"
  else
    echo "timers: not started; run: systemctl --user enable --now vault-sync.timer vault-brief.timer"
  fi
fi

# 4. Repo handling: ship policy (kept if present) and the profile's guard.
conf="$HOME/.config/business-ai"; mkdir -p "$conf"
[ -f "$conf/ship-policy" ] || cp "$here/template/ship-policy" "$conf/ship-policy"
echo "ship: policy in $conf/ship-policy"
if [ "$hook" = 1 ] && [ "$guard" = claude ]; then
  share="$HOME/.local/share/business-ai"; mkdir -p "$share"; install -m 755 "$here/hooks/guard-git.ts" "$share/"
  # register.ts switches an earlier entry for the Python guard to the TypeScript one; then the old file can go.
  node "$here/hooks/register.ts" "$HOME/.claude/settings.json" "$share/guard-git.ts"
  rm -f "$share/guard-git.py"
  # OpenCode reads the Claude skill folder itself; it needs only its own deny rules.
  if command -v opencode >/dev/null; then
    if [ -f "$HOME/.config/opencode/opencode.jsonc" ]; then
      echo "opencode: opencode.jsonc found; add the deny rules by hand (see hooks/register-opencode.ts)"
    else
      node "$here/hooks/register-opencode.ts" "$HOME/.config/opencode/opencode.json" || true
    fi
  elif [ "$name" = opencode ]; then
    echo "opencode: not found, so its deny rules were not added; install it and run setup again" >&2
  fi
fi
if [ -z "$skill" ]; then
  cat <<MSG
agent '$name' has no profile: no skill and no guard were installed. By hand:
  Skill: point the agent's rules file at $vault/AGENTS.md, or copy $tr_dir/skill/SKILL.md into its skills
         folder and replace {{VAULT_DIR}} with $vault
  Guard: in the agent's own deny rules block: git push, gh pr create/merge/ready/close/reopen,
         glab mr create/new/merge/accept/close/reopen, gh repo create/delete/edit, gh release create,
         gh workflow run. Those changes go through ship.
MSG
  [ -n "$custom" ] || echo "  Brief: run setup again with --agent-cmd CMD (the agent's one-shot command that reads the prompt on stdin)."
fi
echo "done. Open $vault in Obsidian; agents start at Home.md."
