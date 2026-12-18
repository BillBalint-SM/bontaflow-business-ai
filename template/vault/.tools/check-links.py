#!/usr/bin/env python3
"""Check every wikilink in the vault: the target note or file exists and a #heading exists in it.
Usage: python3 .tools/check-links.py   (exit 1 and a list when a link is broken)
Skips the private folder Personal and links inside code."""
import pathlib, re, sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
PRIVATE = "Personal"
LINK = re.compile(r"!?\[\[([^\]|#]*)(?:#([^\]|]*))?(?:\|[^\]]*)?\]\]")
CODE = re.compile(r"```.*?```|`[^`\n]*`", re.S)


def norm(h):  # Obsidian drops these characters when it writes a heading link
    return re.sub(r"\s+", " ", re.sub(r"[:^%#|\[\]]", "", h)).strip()


files = [p for p in ROOT.rglob("*") if p.is_file() and not any(
    part.startswith(".") for part in p.relative_to(ROOT).parts)]
notes = {}  # name -> path, both "Note" (for .md) and "file.ext"
for p in files:
    notes.setdefault(p.name, p)
    if p.suffix == ".md":
        notes.setdefault(p.stem, p)
heads = {}

broken = []
for p in files:
    rel = p.relative_to(ROOT)
    if p.suffix != ".md" or rel.parts[0].startswith(PRIVATE):
        continue
    text = CODE.sub("", p.read_text(encoding="utf-8"))
    for n, line in enumerate(text.splitlines(), 1):
        for m in LINK.finditer(line):
            # a table cell escapes the label pipe as "\|", which leaves a trailing backslash
            target, anchor = m.group(1).strip().removesuffix("\\"), (m.group(2) or "").removesuffix("\\") or None
            t = p if not target else notes.get(target) or notes.get(target.split("/")[-1])
            if t is None:
                broken.append(f"{rel}:{n}: no note or file '{target}'")
                continue
            if anchor and not anchor.startswith("^") and t.suffix == ".md":
                if t not in heads:
                    heads[t] = {norm(l.lstrip("#")) for l in t.read_text(encoding="utf-8").splitlines()
                                if re.match(r"#{1,6} ", l)}
                if norm(anchor) not in heads[t]:
                    broken.append(f"{rel}:{n}: no heading '{anchor}' in '{t.stem}'")

print("\n".join(broken) or "All wikilinks resolve.")
sys.exit(1 if broken else 0)
