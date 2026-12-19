#!/usr/bin/env bash
# Checks bin/ship, hooks/guard-git.ts, hooks/register.ts and bin/vault-brief offline: a local bare "origin"
# and a stub gh that only logs its calls. Never touches real repos, settings or the desktop: notify-send is stubbed.
R="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
export HOME=$T/home GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t
mkdir -p "$HOME" "$T/bin"
unset DBUS_SESSION_BUS_ADDRESS  # no path to the real desktop, even if a notice escapes the stub
printf '#!/bin/sh\necho "$@" >> "%s/notify.log"\n' "$T" > "$T/bin/notify-send"; chmod +x "$T/bin/notify-send"
cat > "$T/bin/gh" <<EOF
#!/bin/sh
echo "\$*" >> "$T/gh.log"
[ "\$1 \$2" = "pr view" ] && exit 1
exit 0
EOF
chmod +x "$T/bin/gh"; export PATH=$T/bin:$PATH SHIP_POLICY=$T/policy
fails=0
ok() { if [ "$2" = 0 ]; then echo "ok    $1"; else echo "WRONG $1"; fails=$((fails + 1)); fi; }
O=$T/origin.git; W=$T/site
git init -q --bare -b main "$O"; git clone -q "$O" "$W" 2>/dev/null
# origin looks like GitHub (ship only opens reviews there); insteadOf points its traffic at the local bare repo.
git -C "$W" config url."$O".insteadOf https://github.com/o/site.git; git -C "$W" remote set-url origin https://github.com/o/site.git
cd "$W"; echo a > README.md; git add -A; git commit -qm seed; git "pu""sh" -q origin main; git remote set-head origin main
pushed() { git -C "$O" rev-parse -q --verify "refs/heads/$1" >/dev/null; }
S="$R/bin/ship"

"$S" >/dev/null 2>&1; [ $? = 3 ]; ok "ship: refuses on main" $?
git switch -qc docs-change; mkdir docs; echo x > docs/a.md; git add -A; git commit -qm docs
echo dirty > tmp.txt; "$S" >/dev/null 2>&1; [ $? = 3 ]; ok "ship: refuses a dirty tree" $?; rm tmp.txt
"$S" --auto >/dev/null 2>&1; [ $? = 3 ]; ok "auto: refuses without a policy line" $?
! pushed docs-change; ok "auto refused: nothing pushed" $?
echo "site ^(docs/|README\.md$)" > "$SHIP_POLICY"
echo false > .ship-check; git add -A; git commit -qm check
"$S" --auto >/dev/null 2>&1; [ $? = 3 ]; ok "auto: refuses a change outside the scope (.ship-check)" $?
echo "site ^(docs/|README\.md$|\.ship-check$)" > "$SHIP_POLICY"
"$S" --auto >/dev/null 2>&1; [ $? = 3 ]; ok "ship: refuses when the check fails" $?
! pushed docs-change; ok "failed check: nothing pushed" $?
echo true > .ship-check; git commit -qam "check ok"
"$S" --auto >/dev/null 2>&1; ok "auto: inside the scope exits 0" $?
pushed docs-change; ok "auto: branch pushed" $?
grep -q "^pr create" "$T/gh.log" && grep -q "^pr merge docs-change" "$T/gh.log"; ok "auto: pull request opened and merged" $?
[ "$(git branch --show-current)" = main ]; ok "auto: back on main" $?
echo s > src.js; git add src.js; git commit -qm src; git "pu""sh" -q origin main
git switch -qc move-out; mkdir -p docs; git mv src.js docs/src.js; git commit -qm move
"$S" --auto >/dev/null 2>&1; [ $? = 3 ]; ok "auto: a file moved out of a disallowed path is refused" $?
! pushed move-out; ok "moved file: nothing pushed" $?
git switch -q main
git worktree add -q "$T/wt-folder" -b wt-docs; (cd "$T/wt-folder" && mkdir -p docs && echo w > docs/w.md && git add -A && git commit -qm wt \
  && "$S" --auto >/dev/null 2>&1); ok "auto from a linked worktree: policy found by repo name, exit 0" $?
pushed wt-docs; ok "worktree: branch pushed" $?
[ "$(git -C "$T/wt-folder" branch --show-current)" = wt-docs ]; ok "worktree: stays on its branch after the merge" $?
git worktree remove --force "$T/wt-folder"
: > "$T/gh.log"; git switch -qc code; echo c > app.js; git add -A; git commit -qm code
"$S" >/dev/null 2>&1; ok "plain ship exits 0" $?
grep -q "^pr create" "$T/gh.log" && ! grep -q "^pr merge" "$T/gh.log"; ok "plain ship: pull request, no merge" $?

# push only: unknown host, ssh forms, missing GitHub CLI
git remote set-url origin "git@git.example.org:grp/site.git"; git config --add url."$O".insteadOf "git@git.example.org:grp/site.git"
: > "$T/gh.log"; git switch -qc other-host; echo o > o.js; git add -A; git commit -qm o
out="$("$S" --merge 2>&1)"; rc=$?; [ $rc = 4 ]; ok "unknown host: exit 4" $?
pushed other-host; ok "unknown host: branch pushed" $?
grep -q "not github.com or a GitLab host" <<<"$out" && grep -q "https://git.example.org/grp/site" <<<"$out"; ok "unknown host: reason and web address printed" $?
[ ! -s "$T/gh.log" ]; ok "unknown host: gh never called" $?
git remote set-url origin "ssh://git@git.example.org:2222/grp/site.git"; git config --add url."$O".insteadOf "ssh://git@git.example.org:2222/grp/site.git"
git commit -q --allow-empty -m again; out="$("$S" 2>&1)"; [ $? = 4 ] && grep -q "Open it at: https://git.example.org/grp/site$" <<<"$out"; ok "ssh:// url with port: web address without port" $?
git remote set-url origin https://github.com/o/site.git
mkdir "$T/nogh"; for t in git bash sh sed awk grep tr basename dirname cat; do ln -s "$(command -v $t)" "$T/nogh/$t"; done
git commit -q --allow-empty -m third; out="$(PATH=$T/nogh "$S" 2>&1)"; [ $? = 4 ] && grep -q "GitHub CLI (gh) is not installed" <<<"$out"; ok "missing gh on a GitHub remote: exit 4 naming it" $?

# GitLab: glab stub that only logs; "mr view" fails (no merge request yet)
cat > "$T/bin/glab" <<EOF
#!/bin/sh
echo "\$*" >> "$T/glab.log"
[ "\$1 \$2" = "mr view" ] && exit 1
exit 0
EOF
chmod +x "$T/bin/glab"
git remote set-url origin https://gitlab.example.org/g/site.git; git config --add url."$O".insteadOf https://gitlab.example.org/g/site.git
: > "$T/glab.log"; : > "$T/gh.log"; git switch -q main; git switch -qc gl-plain; echo p > p.js; git add -A; git commit -qm p
"$S" >/dev/null 2>&1; ok "gitlab: plain ship exits 0" $?
grep -q "^mr create .*--source-branch gl-plain" "$T/glab.log" && ! grep -q "^mr merge" "$T/glab.log"; ok "gitlab: merge request opened, not merged" $?
[ ! -s "$T/gh.log" ]; ok "gitlab: gh never called" $?
git switch -q main; git switch -qc gl-auto; mkdir -p docs; echo g > docs/g.md; git add -A; git commit -qm g
: > "$T/glab.log"; "$S" --auto >/dev/null 2>&1; ok "gitlab: auto inside the scope exits 0" $?
grep -q "^mr create" "$T/glab.log" && grep -q "^mr merge gl-auto --yes" "$T/glab.log"; ok "gitlab: auto opens and merges the merge request" $?
git switch -q main; git switch -qc gl-out; echo o > out.js; git add -A; git commit -qm o
: > "$T/glab.log"; "$S" --auto >/dev/null 2>&1; [ $? = 3 ]; ok "gitlab: auto outside the scope refused" $?
! pushed gl-out && [ ! -s "$T/glab.log" ]; ok "gitlab: refused auto pushes nothing, glab not called" $?
git switch -q main; git switch -qc gl-nocli; echo n > n.js; git add -A; git commit -qm n
out="$(PATH=$T/nogh "$S" 2>&1)"; [ $? = 4 ] && grep -q "GitLab CLI (glab) is not installed" <<<"$out"; ok "missing glab on a GitLab remote: exit 4 naming it" $?
git remote set-url origin https://github.com/o/site.git

G="$R/hooks/guard-git.ts"
deny() { printf '{"tool_input":{"command":%s}}' "$(node -e 'console.log(JSON.stringify(process.argv[1]))' "$1")" | node "$G" | grep -q '"deny"'; }
for c in "git push origin main" "git -C x push" "gh pr merge 3 --merge" "gh pr create --fill" "gh repo create a/b --public" \
  "glab mr create --fill" "glab mr merge 3 --yes" "glab mr close 3" "glab mr accept 3" "glab -R a/b mr merge 3"; do
  deny "$c"; ok "hook denies: $c" $?
done
for c in "ship --auto" "git commit -m push" "git -C x pull" "gh pr view 3" "glab mr view 3"; do
  ! deny "$c"; ok "hook allows: $c" $?
done

J=$T/settings.json; echo '{"model":"x","hooks":{"Stop":[]}}' > "$J"
node "$R/hooks/register.ts" "$J" /h/guard-git.ts >/dev/null; node "$R/hooks/register.ts" "$J" /h/guard-git.ts >/dev/null
node -e 'const d = JSON.parse(require("fs").readFileSync(process.argv[1])), h = d.hooks.PreToolUse[0].hooks[0]; process.exit(d.model === "x" && "Stop" in d.hooks && d.hooks.PreToolUse.length === 1 && h.command === "node" && h.args[0] === "/h/guard-git.ts" ? 0 : 1)' "$J"
ok "register: keeps other settings, adds the node hook once" $?
# An install from before the TypeScript port: its python3 entry is switched in place, other hooks stay.
J2=$T/old-settings.json
echo '{"hooks":{"PreToolUse":[{"matcher":"Edit","hooks":[{"type":"command","command":"python3","args":["/x/other.py"]}]},{"matcher":"Bash","hooks":[{"type":"command","command":"python3","args":["/h/guard-git.py"],"onFailure":"block"}]}]}}' > "$J2"
node "$R/hooks/register.ts" "$J2" /h/guard-git.ts | grep -q 'switched'; node "$R/hooks/register.ts" "$J2" /h/guard-git.ts | grep -q 'already in'
node -e 'const p = JSON.parse(require("fs").readFileSync(process.argv[1])).hooks.PreToolUse; process.exit(p.length === 2 && p[0].hooks[0].args[0] === "/x/other.py" && p[1].hooks[0].command === "node" && p[1].hooks[0].args[0] === "/h/guard-git.ts" && p[1].hooks[0].onFailure === "block" && !JSON.stringify(p).includes("guard-git.py") ? 0 : 1)' "$J2"
ok "register: an old python3 guard entry becomes the node one, nothing else changes" $?
echo '{bad' > "$T/bad.json"; ! node "$R/hooks/register.ts" "$T/bad.json" /h/g.ts 2>/dev/null && [ "$(cat "$T/bad.json")" = '{bad' ]
ok "register: leaves invalid JSON untouched" $?

echo 'not json' | node "$G" >/dev/null 2>&1; [ $? != 0 ]; ok "hook: garbage input fails (setting blocks on failure)" $?
grep -q '"onFailure": "block"' "$J"; ok "register: hook blocks when it fails" $?
OC=$T/opencode.json; echo '{"theme":"system","permissions":[{"action":"shell","resource":"*","effect":"ask"}]}' > "$OC"
node "$R/hooks/register-opencode.ts" "$OC" >/dev/null; node "$R/hooks/register-opencode.ts" "$OC" >/dev/null
node -e 'const d = JSON.parse(require("fs").readFileSync(process.argv[1])), p = d.permissions, has = (r) => p.some((x) => x.resource === r); process.exit(d.theme === "system" && p[0].effect === "ask" && p.at(-1).effect === "deny" && p.length === 18 && has("git push *") && ["create", "merge", "close"].every((v) => has(`glab mr ${v} *`)) ? 0 : 1)' "$OC"
ok "opencode: keeps settings, deny rules once and last" $?

V=$T/vault; mkdir -p "$V/.tools"; echo prompt > "$V/.tools/daily-brief-prompt.md"; echo old > "$V/Today.md"
AGENT_CMD='cat; echo "# Today"' "$R/bin/vault-brief" "$V"; ok "brief: exit 0" $?
grep -q "^# Today" "$V/Today.md" && grep -q "^prompt" "$V/Today.md"; ok "brief: agent got the prompt, Today.md written" $?
printf -- '---\nsummary: "Napi eligazítás."\n---\n' > "$V/Today.md"; AGENT_CMD='echo "# Ma"' "$R/bin/vault-brief" "$V"
grep -qxF 'summary: "Napi eligazítás."' "$V/Today.md" && grep -qx '# Ma' "$V/Today.md"; ok "brief: keeps Today.md's own summary line" $?
echo keep > "$V/Today.md"
AGENT_CMD=false "$R/bin/vault-brief" "$V" 2>/dev/null; [ $? = 1 ]; ok "brief: agent failure exits 1" $?
grep -q 'no daily brief' "$T/notify.log"; ok "brief: failure notice goes to the stub" $?
[ "$(cat "$V/Today.md")" = keep ]; ok "brief: failure leaves Today.md unchanged" $?
[ $fails = 0 ] && echo "all passed" || { echo "$fails failed"; exit 1; }
