#!/usr/bin/env python3
"""Add OpenCode deny rules so the agent cannot push, open or merge pull requests directly; `ship` does that.
Usage: register-opencode.py OPENCODE_JSON. Keeps every other setting, adds each rule once, at the end (the last
matching rule wins in OpenCode). An unreadable file is left untouched."""
import json, pathlib, shutil, sys

# "git * push *" also catches "git -C dir push"; it may deny a harmless command such as a commit message saying push.
DENY = ["git push *", "git * push *", "gh pr create *", "gh pr merge *", "gh pr close *", "gh pr ready *", "glab mr create *", "glab mr new *", "glab mr merge *", "glab mr accept *",
        "glab mr close *", "glab mr reopen *", "gh repo create *",
        "gh repo delete *", "gh repo edit *", "gh release create *", "gh workflow run *"]
path = pathlib.Path(sys.argv[1])
try:
    data = json.loads(path.read_text()) if path.exists() else {"$schema": "https://opencode.ai/config.json"}
except json.JSONDecodeError:
    sys.exit(f"opencode: {path} is not plain JSON; not changed. Add shell deny rules for: {', '.join(DENY)}")
rules = data.setdefault("permissions", [])
have = {(r.get("action"), r.get("resource"), r.get("effect")) for r in rules}
new = [{"action": "shell", "resource": d, "effect": "deny"} for d in DENY if ("shell", d, "deny") not in have]
if not new:
    print(f"opencode: rules already in {path}")
    sys.exit(0)
if path.exists():
    shutil.copy(path, path.with_name(path.name + ".bak"))
rules.extend(new)
path.parent.mkdir(parents=True, exist_ok=True)
path.write_text(json.dumps(data, indent=2) + "\n")
print(f"opencode: {len(new)} deny rules added to {path}")
