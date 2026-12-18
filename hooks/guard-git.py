#!/usr/bin/env python3
"""Claude Code PreToolUse hook (Bash): an agent may not push, open, merge or close pull requests directly.
Those actions run only through the `ship` script, whose policy and the owner's approval decide what may merge.
Commits, fetch and pull stay free."""
import json, re, sys

BLOCKED = re.compile(
    r"\bgit\b(?:\s+(?:-[Cc]\s+\S+|--[a-z-]+(?:=\S+)?))*\s+push\b"
    r"|\bgh\s+pr\s+(?:create|merge|ready|close|reopen)\b"
    r"|\bglab\s+(?:-\S+\s+\S+\s+)*mr\s+(?:create|new|merge|accept|close|reopen)\b"
    r"|\bgh\s+(?:repo\s+(?:delete|edit|create)|release\s+create|workflow\s+run)\b"
)

cmd = (json.load(sys.stdin).get("tool_input") or {}).get("command", "")
if BLOCKED.search(cmd):
    print(json.dumps({"hookSpecificOutput": {
        "hookEventName": "PreToolUse", "permissionDecision": "deny",
        "permissionDecisionReason": "Blocked: push, pull request, merge and repo changes run only through `ship` "
            "(`ship --auto` inside the policy, `ship --merge` after the owner's yes). See the vault's AGENTS.md."}}))
