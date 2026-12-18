#!/usr/bin/env bash
# Opt-in check under the real user systemd: runs the filled brief and sync services once, with a vault path and an
# agent command full of characters systemd treats specially. Installs two units named bai-selftest-* in
# ~/.config/systemd/user and removes them at the end; touches nothing else of the user's setup.
R="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
T=$(mktemp -d); U="$HOME/.config/systemd/user"
cleanup() { systemctl --user stop bai-selftest-brief.service bai-selftest-sync.service 2>/dev/null
  rm -f "$U"/bai-selftest-*.service "$T/s.service"; systemctl --user daemon-reload; rm -rf "$T"; }
trap cleanup EXIT
fails=0
ok() { if [ "$2" = 0 ]; then echo "ok    $1"; else echo "WRONG $1"; fails=$((fails + 1)); fi; }
V="$T/My \"50%\" Vault"; O="$T/origin.git"; B="$T/agent bin"
mkdir -p "$B"
cp -r "$R/template/vault/." "$V/" 2>/dev/null || { mkdir -p "$V"; cp -r "$R/template/vault/." "$V/"; }
git init -q --bare -b main "$O"
git -C "$V" init -q -b main; git -C "$V" remote add origin "$O"
git -C "$V" -c user.name=t -c user.email=t@t add -A; git -C "$V" -c user.name=t -c user.email=t@t commit -qm seed
# A fake agent that echoes its argument and the first prompt line, so the test sees what systemd passed through.
printf '#!/bin/sh\necho "# Today from $1"; head -n1\n' > "$B/fake-agent"; chmod +x "$B/fake-agent"
agent='fake-agent "50% \"quoted\""'
for u in vault-brief vault-sync; do
  python3 -I "$R/lib/fill.py" "$R/systemd/$u.service" "$V" "$agent" "$B" \
    | sed "s|%h/.local/bin/$u|$R/bin/$u|" > "$U/bai-selftest-${u#vault-}.service"
done
# The sync service needs git identity and no desktop notices in a test.
sed -i '/^\[Service\]/a Environment="GIT_AUTHOR_NAME=t" "GIT_AUTHOR_EMAIL=t@t" "GIT_COMMITTER_NAME=t" "GIT_COMMITTER_EMAIL=t@t"' "$U/bai-selftest-sync.service"
systemctl --user daemon-reload

systemctl --user start bai-selftest-brief.service; ok "brief service: run succeeded" $?
grep -qF '# Today from 50% "quoted"' "$V/Today.md"; ok "brief: agent command reached the agent intact" $?
grep -qF "The vault is the folder $V." "$V/Today.md"; ok "brief: vault path reached the script intact" $?
systemctl --user start bai-selftest-sync.service; ok "sync service: run succeeded" $?
git -C "$O" ls-tree -r --name-only main | grep -qx Today.md; ok "sync: the brief reached the remote" $?
[ $fails = 0 ] && echo "all passed" || { echo "$fails failed"; exit 1; }
