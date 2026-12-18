#!/usr/bin/env python3
"""Print a template with {{VAULT_DIR}}, {{AGENT_CMD}}, {{AGENT_DIR}} and {{BIN_DIR}} filled in.
Usage: fill.py TEMPLATE VAULT_DIR AGENT_CMD AGENT_DIR [BIN_DIR]
In a systemd unit (.service) the values sit inside Environment="...": escape \\ and " for systemd's quoting and
% for its specifiers ($ has no meaning there). In a launchd plist they sit in <string> elements: escape &, < and >.
Other templates get the values as they are."""
import sys
from xml.sax.saxutils import escape

path, *values = sys.argv[1:]
unit, plist = path.endswith(".service"), path.endswith(".plist")
text = open(path, encoding="utf-8").read()
for key, value in zip(("VAULT_DIR", "AGENT_CMD", "AGENT_DIR", "BIN_DIR"), values):
    if unit:
        value = value.replace("\\", "\\\\").replace('"', '\\"').replace("%", "%%")
    elif plist:
        value = escape(value)
    text = text.replace("{{" + key + "}}", value)
print(text, end="")
