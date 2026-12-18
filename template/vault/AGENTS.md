---
updated: 2026-01-01
---
# Vault rules for agents

- Start at `Home.md`. Pick the one hub for the task, read it in full, then open only the notes it names. Do not scan the whole vault.
- Save each new fact in the note that owns it, usually the hub, with the date and source: `(source, YYYY-MM-DD)`.
- Several sessions may write the vault at once: re-read a note right before editing it, change only the exact lines you mean (never rewrite a whole file from an earlier read), and take the next DEC number from a fresh read of [[Decision log]] just before adding the row.
- Replace outdated facts in place. Never add a second line that contradicts the first.
- Every owner decision or preference, style corrections included, goes first as a new row at the top of [[Decision log]] before the next step of the task. If it changes a rule, rewrite that rule's one line in its hub in the same step and cite the DEC number. Approvals of single external actions (publish, send, deploy, spend, push, merge) go to [[Approval log]] with the owner's words.
- Create a new note only for a new item the hub already lists, or when the owner asks. Give it frontmatter and link it from the hub. No home for something? Ask.
- Ask before deleting, merging, moving or renaming notes. Moves must update every link.
- Never store passwords, API keys, or ID, bank or card numbers. The sync refuses to commit obvious secrets.
- Private: `Personal/`. It is git-ignored and never leaves this computer. Read it only when the task needs it, and never export it.
- Do not use `# | ^ : [ ] %%` in note names, because they break links.
- Write links the Obsidian way: `[[Note]]` or `[[Note#Exact heading text]]`. Never use Markdown links or GitHub-style anchors to vault notes. To cite a table row, link the note with the ID as label: `[[Decision log|DEC-001]]`.
- Push, pull request and merge run only through `ship` (a hook blocks the direct commands). `ship --auto` may merge a change the ship policy covers; anything else waits for the owner's yes, then `ship --merge`, and the approval goes to [[Approval log]].
- `Today.md` is the daily brief, rewritten every morning by `vault-brief`; do not edit it by hand.
- After editing, renaming or moving notes, run `python3 .tools/check-links.py` and fix every link it reports. The timed sync runs it too and raises a desktop notice when a link is broken.
