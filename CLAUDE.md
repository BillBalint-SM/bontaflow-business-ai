# BontaFlow Business AI

An Obsidian business vault system for AI agents: vault skeleton, agent skill, timed git sync, daily brief, and
`ship` with an agent guard. What it does and how to set it up: `README.md`.

- **No private data:** the repo's files, tests and the maintainers' own commits hold no real names (GitHub-authored merge commits carry the account's email; accepted), emails, phone numbers, home paths,
  account names or business facts. Features take their values from settings, never from someone's own setup. Grep the
  tree for personal data before each commit; the result must be empty.
- **Check:** `node_modules/.bin/tsc -p . && tests/test.sh && tests/test-ship.sh` after `npm ci` (offline, throwaway HOME). `tests/test-systemd.sh` is opt-in: it
  runs the services once under your real user systemd and removes its temporary units.
- **Licence:** MIT (`LICENSE`).
- Current state and open work: `STATUS.md`.
