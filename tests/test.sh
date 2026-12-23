#!/usr/bin/env bash
# End-to-end check of setup.sh and bin/vault-sync in a throwaway HOME with a local bare "origin".
# Never touches the real home folder: HOME points into a temp dir, notify-send is stubbed.
R="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
export HOME=$T/home GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t
mkdir -p "$HOME" "$T/bin"
unset DBUS_SESSION_BUS_ADDRESS  # no path to the real desktop, even if a notice escapes the stub
printf '#!/bin/sh\necho "$@" >> "%s/notify.log"\n' "$T" > "$T/bin/notify-send"; chmod +x "$T/bin/notify-send"
export PATH=$T/bin:$PATH
# Most checks look at the systemd units; the launchd branch has its own checks below. Both run on every runner.
export BUSINESS_AI_PLATFORM=linux
V="$HOME/My Vault & Co"; O=$T/origin.git; S="$HOME/.local/bin/vault-sync"
git init -q --bare -b main "$O"
fails=0
ok() { if [ "$2" = 0 ]; then echo "ok    $1"; else echo "WRONG $1"; fails=$((fails + 1)); fi; }
remote_has() { git -C "$O" ls-tree -r --name-only main | grep -qx "$1"; }

"$R/setup.sh" --vault "$V" --remote "$O" --no-timer >/dev/null; ok "setup: exit 0" $?
BUSINESS_AI_PLATFORM=macos "$R/setup.sh" --vault "$T/pv" --no-timer --no-hook 2>&1 | grep -qx 'platform: macos'; ok "setup: reports the faked platform" $?
BUSINESS_AI_PLATFORM= "$R/setup.sh" --vault "$T/pv" --no-timer --no-hook 2>&1 | grep -qE '^platform: (linux|macos|wsl)$'; ok "setup: reports a detected platform" $?
# WSL without systemd: refused before anything is written, with the fix text; with systemd it is Linux behaviour.
WV="$T/wsl-vault"; WH=$T/wsl-home; mkdir "$WH"
HOME=$WH BUSINESS_AI_PLATFORM=wsl BUSINESS_AI_SYSTEMD=0 "$R/setup.sh" --vault "$WV" --no-timer >"$T/wsl.out" 2>&1; [ $? = 1 ]; ok "wsl without systemd: refused (exit 1)" $?
grep -q 'systemd=true' "$T/wsl.out" && grep -q '/etc/wsl.conf' "$T/wsl.out" && grep -q 'wsl --shutdown' "$T/wsl.out"; ok "wsl without systemd: prints the wsl.conf fix and the restart command" $?
[ ! -e "$WV" ] && [ -z "$(ls -A "$WH")" ]; ok "wsl without systemd: nothing created" $?
HOME=$WH BUSINESS_AI_PLATFORM=wsl BUSINESS_AI_SYSTEMD=1 "$R/setup.sh" --vault "$WV" --no-timer >/dev/null 2>&1; ok "wsl with systemd: setup succeeds" $?
[ -f "$WV/Home.md" ] && [ -f "$WH/.config/business-ai/ship-policy" ]; ok "wsl with systemd: same files as on Linux" $?
[ -x "$HOME/.local/bin/vault-notify" ]; ok "setup: notify helper installed" $?
[ -f "$V/Home.md" ] && [ -f "$V/Work/Decisions/Decision log.md" ]; ok "setup: skeleton copied" $?
remote_has Home.md; ok "setup: vault on the remote" $?
! remote_has Personal/README.md; ok "setup: Personal/ never on the remote" $?
grep -qxF "My vault is at: $V" "$HOME/.claude/skills/business-vault/SKILL.md"; ok "setup: skill names the vault (space and & kept)" $?
grep -qF "VAULT_DIR=$V\"" "$HOME/.config/systemd/user/vault-sync.service"; ok "setup: service names the vault" $?
[ -x "$S" ]; ok "setup: sync script installed" $?
(cd "$V" && node .tools/check-links.ts >/dev/null); ok "skeleton: every link resolves" $?

echo 'local edit' >> "$V/Home.md"
"$R/setup.sh" --vault "$V" --no-timer >/dev/null; ok "setup again: exit 0" $?
grep -q 'local edit' "$V/Home.md"; ok "setup again: existing vault kept" $?
for b in ship vault-brief; do [ -x "$HOME/.local/bin/$b" ] || false; done; ok "setup: ship and vault-brief installed" $?
grep -q guard-git.ts "$HOME/.claude/settings.json" && [ -f "$HOME/.local/share/business-ai/guard-git.ts" ]; ok "setup: guard hook registered" $?
# An install from before the TypeScript port: Python guard and Python link check only. A rerun moves both over.
SH="$HOME/.local/share/business-ai"; touch "$SH/guard-git.py"; rm "$V/.tools/check-links.ts"
node -e 'const fs = require("fs"), f = process.argv[1], d = JSON.parse(fs.readFileSync(f)); const h = d.hooks.PreToolUse.find((e) => JSON.stringify(e).includes("guard-git")).hooks[0]; h.command = "python3"; h.args = [process.argv[2]]; fs.writeFileSync(f, JSON.stringify(d))' "$HOME/.claude/settings.json" "$SH/guard-git.py"
"$R/setup.sh" --vault "$V" --no-timer >/dev/null; ok "setup over a Python install: exit 0" $?
[ "$(grep -c guard-git "$HOME/.claude/settings.json")" = 1 ] && grep -q "\"$SH/guard-git.ts\"" "$HOME/.claude/settings.json" && grep -q '"command": "node"' "$HOME/.claude/settings.json" && [ ! -e "$SH/guard-git.py" ]
ok "setup over a Python install: one guard entry, on node, old file gone" $?
[ -f "$V/.tools/check-links.ts" ] && (cd "$V" && node .tools/check-links.ts >/dev/null); ok "setup over a Python install: vault gets the TypeScript link check" $?
grep -qF "PATH=$(dirname "$(command -v node)"):" "$HOME/.config/systemd/user/vault-sync.service"; ok "setup: sync service PATH holds Node's folder" $?
grep -qF ":$(dirname "$(command -v node)"):" "$HOME/.config/systemd/user/vault-brief.service"; ok "setup: brief service PATH holds Node's folder (the agent's guard hook runs on it)" $?
[ -f "$HOME/.config/business-ai/ship-policy" ]; ok "setup: ship policy placed" $?
grep -qF 'AGENT_CMD=claude -p"' "$HOME/.config/systemd/user/vault-brief.service"; ok "setup: brief service names the agent" $?
printf '#!/bin/sh\n' > "$T/bin/claude"; chmod +x "$T/bin/claude"; "$R/setup.sh" --vault "$V" --no-timer >/dev/null 2>&1
grep -qF "PATH=$T/bin:" "$HOME/.config/systemd/user/vault-brief.service"; ok "setup: brief service PATH holds the agent's folder" $?
git init -q --bare "$T/other.git"
! "$R/setup.sh" --vault "$V" --remote "$T/other.git" --no-timer >/dev/null 2>&1; ok "setup: refuses to change an existing origin" $?
[ "$(git -C "$V" remote get-url origin)" = "$O" ]; ok "setup: origin unchanged" $?
H2=$T/h2; mkdir -p "$H2/.claude/skills" "$T/linked"; echo mine > "$T/linked/SKILL.md"; ln -s "$T/linked" "$H2/.claude/skills/business-vault"
! HOME=$H2 "$R/setup.sh" --vault "$H2/v" --no-timer --no-hook >/dev/null 2>&1; ok "setup: refuses a linked skill" $?
[ "$(cat "$T/linked/SKILL.md")" = mine ]; ok "setup: linked skill untouched" $?
[ ! -e "$H2/v" ]; ok "setup: refused before creating the vault" $?
mkdir -p "$T/full"; echo x > "$T/full/a.txt"
! "$R/setup.sh" --vault "$T/full" --no-timer >/dev/null 2>&1; ok "setup: refuses a non-empty folder without Home.md" $?

echo 'clean note' > "$V/Work/note.md"
VAULT_DIR="$V" "$S" 2>/dev/null; ok "sync: clean change exit 0" $?
remote_has Work/note.md; ok "sync: change reached the remote" $?
echo 'secret' > "$V/Personal/private.md"; VAULT_DIR="$V" "$S" 2>/dev/null
! remote_has Personal/private.md; ok "sync: Personal/ stays local" $?

# Without notify-send the installed commands (standalone, own PATH) must still run and fall back to stderr.
printf 'key = AKIA%s\n' "$(printf 'A%.0s' {1..16})" > "$V/leak.md"
mkdir -p "$T/nonotify"; for c in bash env git node awk grep cut sort tr date dirname sed cat; do ln -sf "$(command -v $c)" "$T/nonotify/$c"; done
: > "$T/notify.log"; env PATH="$T/nonotify" VAULT_DIR="$V" "$S" 2>"$T/err2"; [ $? = 1 ]; ok "notice: secret still stops without notify-send" $?
grep -q 'Vault: possible secret' "$T/err2" && ! grep -q AKIA "$T/err2" && [ ! -s "$T/notify.log" ]; ok "notice: helper falls back to stderr" $?
rm "$V/leak.md"
echo "key = AKIA$(printf 'A%.0s' {1..16})" > "$V/leak.md"
VAULT_DIR="$V" "$S" 2>"$T/err"; [ $? = 1 ]; ok "secret: exit 1" $?
! remote_has leak.md; ok "secret: not on the remote" $?
! grep -q AKIA "$T/err" "$T/notify.log" 2>/dev/null; ok "secret: value never printed" $?
rm "$V/leak.md"

echo '[[No such note]]' > "$V/Work/broken.md"
VAULT_DIR="$V" "$S" 2>/dev/null; ok "broken link does not block (exit 0)" $?
grep -q 'broken links' "$T/notify.log"; ok "broken link notifies" $?

L="$HOME/local-only"; "$R/setup.sh" --vault "$L" --no-timer >/dev/null
echo n > "$L/Work/n.md"; VAULT_DIR="$L" "$S" 2>/dev/null; ok "sync without a remote: exit 0" $?
[ -z "$(git -C "$L" status --porcelain)" ]; ok "sync without a remote: committed" $?
E=$T/empty.git; git init -q --bare -b main "$E"; git -C "$L" remote add origin "$E"
echo m > "$L/Work/m.md"; VAULT_DIR="$L" "$S" 2>/dev/null; ok "sync to a remote added later (empty): exit 0" $?
git -C "$E" ls-tree -r --name-only main | grep -qx Work/m.md; ok "sync to an empty remote: pushed" $?
echo m2 >> "$L/Work/m.md"; VAULT_DIR="$L" "$S" 2>/dev/null; ok "sync again (now tracked): exit 0" $?
[ "$(git -C "$E" rev-parse main)" = "$(git -C "$L" rev-parse HEAD)" ]; ok "sync again: remote up to date" $?
# Agent profiles: --agent claude and opencode write what the plain install writes. Same paths each time, then compared.
printf '#!/bin/sh\n' > "$T/bin/opencode"; chmod +x "$T/bin/opencode"
profile() { # NAME SETUP_ARGS...: install into a fixed throwaway HOME, keep its files under NAME
  local n=$1; shift; rm -rf "$T/pr"; mkdir -p "$T/pr/home"
  HOME=$T/pr/home "$R/setup.sh" --vault "$T/pr/v" --no-timer "$@" >"$T/$n.out" 2>&1 || return 1
  find "$T/pr" -name .git -prune -o -type f -print | sort | while read -r f; do echo "=== $f"; cat "$f"; done > "$T/$n.files"
}
profile plain && profile claude --agent claude && cmp -s "$T/plain.files" "$T/claude.files"; ok "agent claude: same files as the default install" $?
profile oldoc --agent-cmd 'opencode run "$(cat)"' && profile oc --agent opencode && cmp -s "$T/oldoc.files" "$T/oc.files"; ok "agent opencode: same files as today's OpenCode install, brief command included" $?
profile own --agent opencode --agent-cmd 'claude -p' && cmp -s "$T/plain.files" "$T/own.files"; ok "agent opencode: an explicit --agent-cmd wins" $?
rm "$T/bin/opencode"
# Only checkable where no real opencode is installed (CI).
command -v opencode >/dev/null || { profile nobin --agent opencode && grep -q 'deny rules were not added' "$T/nobin.out"; ok "agent opencode without opencode: says the deny rules are missing" $?; }
profile other --agent zed; ok "agent unknown: exit 0" $?
UH=$T/pr/home
[ -f "$T/pr/v/Home.md" ] && [ -f "$UH/.config/systemd/user/vault-sync.timer" ] && [ -x "$UH/.local/bin/ship" ]; ok "agent unknown: vault, timers and scripts installed" $?
[ ! -e "$UH/.claude" ] && [ ! -e "$UH/.config/opencode" ] && [ ! -e "$UH/.local/share/business-ai" ]; ok "agent unknown: no skill and no guard written" $?
grep -qF "template/skill/SKILL.md" "$T/other.out" && grep -qF "git push" "$T/other.out" && grep -qF -- "--agent-cmd" "$T/other.out"; ok "agent unknown: prints the skill, guard and brief steps" $?
! (VAULT_DIR="$T/pr/v" AGENT_CMD="$(sed -n 's/^Environment="AGENT_CMD=\(.*\)"$/\1/p' "$UH/.config/systemd/user/vault-brief.service" | sed 's/\\"/"/g')" "$UH/.local/bin/vault-brief" 2>"$T/brief.err") && grep -q -- '--agent-cmd' "$T/brief.err"; ok "agent unknown: the brief fails and says to set --agent-cmd (no other agent runs)" $?
! grep -qF 'PATH=.:' "$UH/.config/systemd/user/vault-brief.service"; ok "agent unknown: no relative folder on the brief PATH" $?
"$R/setup.sh" --help | grep -q -- '--agent NAME'; ok "help: lists --agent" $?

# Hungarian skeleton: same files and link targets as English, links resolve, no English template line left.
HH=$T/hh; mkdir "$HH"; HUV="$T/hu vault"
! HOME=$HH "$R/setup.sh" --vault "$HUV" --lang de --no-timer --no-hook >/dev/null 2>&1 && [ ! -e "$HUV" ]; ok "lang: unknown language refused before anything is written" $?
HOME=$HH "$R/setup.sh" --vault "$HUV" --lang hu --no-timer --no-hook >/dev/null; ok "lang hu: setup exit 0" $?
(cd "$HUV" && node .tools/check-links.ts >/dev/null); ok "lang hu: every link resolves" $?
# Compares the skeleton (and installed skill) of a fresh vault with the English templates: prints each leaked line.
leaks() {
python3 -I - "$R/template" "$1" "$2" <<'PY2'
import pathlib, re, sys
tpl, vault, skill = (pathlib.Path(a) for a in sys.argv[1:])
en_root = tpl / "vault"
# Lines that are the same in both languages: markup, frontmatter keys, and words Hungarian shares.
SAME = re.compile(r"^(---|updated: .*|name: business-vault|[|\s-]+|# Marketing)$")
links = lambda t: set(re.findall(r"\[\[([^\]|#\\]*)", re.sub(r"`[^`\n]*`", "", t)))  # examples in code are text
def lines(p):  # .gitignore: only its comments are prose
    ls = {l.strip() for l in p.read_text(encoding="utf-8").splitlines()} - {""}
    return {l for l in ls if l.startswith("#")} if p.name == ".gitignore" else ls
bad = []
en_files = sorted(p.relative_to(en_root) for p in en_root.rglob("*") if p.is_file())
got = sorted(p.relative_to(vault) for p in vault.rglob("*") if p.is_file() and ".git" not in p.relative_to(vault).parts)
if en_files != got: bad.append(f"files differ: {sorted(set(en_files) ^ set(got))}")
pairs = [(en_root / f, vault / f) for f in en_files if f.suffix in (".md", "") and f.name != "check-links.ts"]
pairs.append((tpl / "skill/SKILL.md", skill))
for en, hu in pairs:
    e, h = en.read_text(encoding="utf-8"), hu.read_text(encoding="utf-8")
    if links(e) != links(h): bad.append(f"{hu.name}: link targets differ")
    rules = lambda t: [l for l in t.splitlines() if l.strip() and not l.startswith("#")]
    if en.name == ".gitignore" and rules(e) != rules(h): bad.append(".gitignore: ignore rules differ")
    bad += [f"{hu.name}: {l}" for l in sorted(lines(en) & lines(hu)) if not SAME.match(l)]
if bad: print("\n".join(bad))
PY2
}
[ -z "$(leaks "$HUV" "$HH/.claude/skills/business-vault/SKILL.md")" ]; ok "lang hu: same files and links, no English template line" $?
leaks "$HUV" "$HH/.claude/skills/business-vault/SKILL.md" | sed 's/^/      /'
grep -qxF "A vaultom helye: $HUV" "$HH/.claude/skills/business-vault/SKILL.md"; ok "lang hu: Hungarian skill names the vault" $?
leaks "$V" "$HOME/.claude/skills/business-vault/SKILL.md" | grep -qxF 'Finance.md: - (Add facts here, each with its date and source.)'; ok "lang hu: the check reports English lines (run on an English vault)" $?

# macOS: two launchd agents, values XML-escaped, loaded through launchctl (stubbed) and replaced on a rerun.
HM=$T/hm; MV="$T/mac <&> \"vault\""; MA='fake-agent "a & b" <x>'
printf '#!/bin/sh\necho "$@" >> "%s/launchctl.log"\n' "$T" > "$T/bin/launchctl"; chmod +x "$T/bin/launchctl"
mac_setup() { HOME=$HM BUSINESS_AI_PLATFORM=macos "$R/setup.sh" --vault "$MV" --agent-cmd "$MA" --no-hook "$@" >/dev/null 2>&1; }
mac_setup; ok "macos setup: exit 0" $?
python3 -I - "$HM/Library/LaunchAgents" "$MV" "$MA" "$HM/.local/bin" <<'PY'; ok "macos setup: both agents parse, values intact, 300 s and 07:00, run at load" $?
import plistlib, sys
d, vault, agent, bin_ = sys.argv[1:]
s = plistlib.load(open(d + "/local.business-ai.vault-sync.plist", "rb"))
b = plistlib.load(open(d + "/local.business-ai.vault-brief.plist", "rb"))
assert s["Label"] == "local.business-ai.vault-sync" and b["Label"] == "local.business-ai.vault-brief"
assert s["EnvironmentVariables"]["VAULT_DIR"] == vault == b["EnvironmentVariables"]["VAULT_DIR"]
assert b["EnvironmentVariables"]["AGENT_CMD"] == agent
assert s["ProgramArguments"] == [bin_ + "/vault-sync"] and b["ProgramArguments"] == [bin_ + "/vault-brief"]
assert s["StartInterval"] == 300 and b["StartCalendarInterval"] == {"Hour": 7, "Minute": 0}
assert s["RunAtLoad"] is True and b["RunAtLoad"] is True
PY
[ ! -e "$HM/.config/systemd" ]; ok "macos setup: no systemd units" $?
[ "$(grep -cE '^bootstrap gui/.*local.business-ai.vault-(sync|brief).plist$' "$T/launchctl.log")" = 2 ]; ok "macos setup: both agents loaded" $?
: > "$T/launchctl.log"; mac_setup; ok "macos setup again: exit 0" $?
grep -q '^bootout gui/.*/local.business-ai.vault-sync$' "$T/launchctl.log" && [ "$(grep -c '^bootstrap' "$T/launchctl.log")" = 2 ]; ok "macos setup again: old agents unloaded, new ones loaded" $?
: > "$T/launchctl.log"; mac_setup --no-timer; [ ! -s "$T/launchctl.log" ]; ok "macos setup --no-timer: nothing loaded" $?

# Notices on macOS: osascript gets title and body as arguments, quotes intact.
mkdir -p "$T/osa"; ln -sf "$(command -v bash)" "$T/osa/bash"
printf '#!/bin/sh\nfor a in "$@"; do echo "[$a]"; done >> "%s/osa.log"\n' "$T" > "$T/osa/osascript"; chmod +x "$T/osa/osascript"
env PATH="$T/osa" "$R/bin/vault-notify" 'Vault: "quoted" title' "it's a body" 2>"$T/osa.err"
grep -qxF '[Vault: "quoted" title]' "$T/osa.log" && grep -qxF "[it's a body]" "$T/osa.log" && [ ! -s "$T/osa.err" ]; ok "notice: osascript gets quoted text intact" $?
if [ -x /usr/bin/osascript ]; then
  ln -sf /usr/bin/osascript "$T/osa/osascript"
  env PATH="$T/osa" "$R/bin/vault-notify" 'Vault: "quoted" title' "it's a \"body\"" 2>"$T/osa.err"
  [ ! -s "$T/osa.err" ]; ok "notice: the real osascript accepts quoted text" $?
fi
[ $fails = 0 ] && echo "all passed" || { echo "$fails failed"; exit 1; }
