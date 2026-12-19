#!/usr/bin/env bash
# Opt-in check under the real launchd (macOS): loads the filled brief and sync agents under temporary unique labels
# (bai-selftest-<pid>.*) in ~/Library/LaunchAgents, lets each run once at load, with a vault path and an agent command
# full of characters XML treats specially, then unloads and removes them. Touches nothing else of the user's setup.
R="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
T=$(mktemp -d); A="$HOME/Library/LaunchAgents"; dom="gui/$(id -u)"; id="bai-selftest-$$"
own=0  # 1 once setup loaded the real labels below; only then are they ours to unload
cleanup() { for u in brief sync; do launchctl bootout "$dom/$id.$u" 2>/dev/null; rm -f "$A/$id.$u.plist"; done
  [ $own = 1 ] && for u in sync brief; do launchctl bootout "$dom/local.business-ai.vault-$u" 2>/dev/null; done
  rm -rf "$T"; }
trap cleanup EXIT
fails=0
ok() { if [ "$2" = 0 ]; then echo "ok    $1"; else echo "WRONG $1"; fails=$((fails + 1)); fi; }
# launchd starts jobs on its own schedule: wait up to 60 s for the result.
wait_for() { n=0; until eval "$1"; do n=$((n + 1)); [ $n -lt 60 ] || return 1; sleep 1; done; }
V="$T/My \"50%\" & <Co> Vault"; O="$T/origin.git"; B="$T/agent bin"
mkdir -p "$V" "$B" "$A"; cp -r "$R/template/vault/." "$V/"
git init -q --bare -b main "$O"
git -C "$V" init -q -b main; git -C "$V" remote add origin "$O"
git -C "$V" config user.name t; git -C "$V" config user.email t@t
git -C "$V" add -A; git -C "$V" commit -qm seed; git -C "$V" push -q origin main
# A fake agent that echoes its argument and the first prompt line, so the test sees what launchd passed through.
printf '#!/bin/sh\necho "# Today from $1"; head -n1\n' > "$B/fake-agent"; chmod +x "$B/fake-agent"
agent='fake-agent "50% & \"quoted\" <x>"'
for u in brief sync; do
  f="$A/$id.$u.plist"
  node "$R/lib/fill.ts" "$R/launchd/vault-$u.plist" "$V" "$agent" "$B" "$R/bin" "$(dirname "$(command -v node)")" > "$f"
  plutil -replace Label -string "$id.$u" "$f" && plutil -insert StandardErrorPath -string "$T/$u.err" "$f"
done

launchctl bootstrap "$dom" "$A/$id.brief.plist"; ok "brief agent: loaded" $?
wait_for 'grep -qF "# Today from" "$V/Today.md" 2>/dev/null'; ok "brief: ran at load, Today.md written" $?
grep -qF '# Today from 50% & "quoted" <x>' "$V/Today.md"; ok "brief: agent command reached the agent intact" $?
grep -qF "The vault is the folder $V." "$V/Today.md"; ok "brief: vault path reached the script intact" $?
launchctl bootstrap "$dom" "$A/$id.sync.plist"; ok "sync agent: loaded" $?
wait_for 'git -C "$O" show main:Today.md 2>/dev/null | grep -qF "# Today from"'; ok "sync: ran at load, the brief's commit is on the remote" $?

# setup itself, with a throwaway HOME: loads both agents, and a rerun replaces them. Skipped when this user already
# has the real agents, so their setup is never touched.
if launchctl print "$dom/local.business-ai.vault-sync" >/dev/null 2>&1; then echo "skip  setup load: real agents present"
else
  own=1; H="$T/home"; mkdir -p "$H"
  st() { HOME="$H" PATH="$B:$PATH" "$R/setup.sh" --vault "$T/sv" --agent-cmd fake-agent --no-hook >/dev/null 2>"$T/setup.err"; }
  loaded() { launchctl print "$dom/local.business-ai.vault-sync" >/dev/null 2>&1 \
    && launchctl print "$dom/local.business-ai.vault-brief" >/dev/null 2>&1; }
  st; ok "setup: exit 0" $?
  loaded; ok "setup: both agents loaded" $?
  st; ok "setup again: replaced cleanly, exit 0" $?
  loaded; ok "setup again: both agents loaded" $?
  [ -s "$T/setup.err" ] && cat "$T/setup.err"
fi
[ $fails = 0 ] && echo "all passed" || { for u in brief sync; do echo "--- $u stderr:"; cat "$T/$u.err" 2>/dev/null; done
  echo "$fails failed"; exit 1; }
