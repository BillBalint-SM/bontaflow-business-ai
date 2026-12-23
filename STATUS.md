# Status

## Works today

- Vault skeleton (English, or Hungarian with `--lang hu`), agent skill, 5-minute git sync with a secret filter and a link check, `setup.sh` (Linux with systemd, macOS with launchd,
  WSL2 with systemd; without systemd it stops before writing and prints the fix).
- Repo handling: `ship` with a per-repo auto-merge policy and a `.ship-check` gate; the agent guard blocks a direct
  push, pull request, merge and repo change.
- Daily brief at 07:00 (`vault-brief`), for any agent with a one-shot command, pinned to the vault folder.
- Agent profiles: `setup.sh --agent claude|opencode`; another name installs vault and timers and prints the manual steps.
- Agents: Claude Code and OpenCode checked in real runs (the guard blocked a real push, and let it through without the
  guard; the brief ran from the systemd unit; guards rechecked 2026-12-24 on the profile installs). Codex, Gemini CLI, Cursor and Copilot CLI: manual steps in the README,
  untested.

Runtime: the hook, link check and setup helpers are TypeScript run by Node 22.18 or later (23.6+ on the 23 line).

Checks: `tsc`, `tests/test.sh` and `tests/test-ship.sh` (offline, throwaway HOME, stub `gh`); `tests/test-systemd.sh` opt-in
under the real user systemd; `tests/test-launchd.sh` the same under launchd (macOS CI).

## Open

1. Profiles and real-run checks for Codex, Gemini CLI, Cursor and Copilot CLI.
2. A real WSL2 run (the WSL checks run with a faked platform).
