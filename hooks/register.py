#!/usr/bin/env python3
"""Register guard-git.py as a Bash PreToolUse hook in a Claude Code settings file. Safe to run again.
Usage: register.py SETTINGS_JSON HOOK_PATH. Keeps every other setting; an unreadable file is left untouched."""
import json, pathlib, shutil, sys

path, hook = pathlib.Path(sys.argv[1]), sys.argv[2]
try:
    data = json.loads(path.read_text()) if path.exists() else {}
except json.JSONDecodeError:
    sys.exit(f"hook: {path} is not valid JSON; not changed. Add the hook by hand: python3 {hook}")
entries = data.setdefault("hooks", {}).setdefault("PreToolUse", [])
if any(hook in h.get("args", []) for e in entries for h in e.get("hooks", [])):
    print(f"hook: already in {path}")
    sys.exit(0)
if path.exists():
    shutil.copy(path, path.with_name(path.name + ".bak"))
entries.append({"matcher": "Bash", "hooks": [{"type": "command", "command": "python3", "args": [hook], "onFailure": "block"}]})
path.parent.mkdir(parents=True, exist_ok=True)
path.write_text(json.dumps(data, indent=2) + "\n")
print(f"hook: added to {path}")
