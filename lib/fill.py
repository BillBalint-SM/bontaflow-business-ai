#!/usr/bin/env python3
"""Print a template with {{VAULT_DIR}}, {{AGENT_CMD}} and {{AGENT_DIR}} filled in.
Usage: fill.py TEMPLATE VAULT_DIR AGENT_CMD AGENT_DIR
In a systemd unit (.service) the values sit inside Environment="...": escape \\ and " for systemd's quoting and
% for its specifiers ($ has no meaning there). Other templates get the values as they are."""
import sys

path, *values = sys.argv[1:]
unit = path.endswith(".service")
text = open(path, encoding="utf-8").read()
for key, value in zip(("VAULT_DIR", "AGENT_CMD", "AGENT_DIR"), values):
    if unit:
        value = value.replace("\\", "\\\\").replace('"', '\\"').replace("%", "%%")
    text = text.replace("{{" + key + "}}", value)
print(text, end="")
