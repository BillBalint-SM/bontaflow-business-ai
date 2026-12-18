# Status

## Works today

- Vault skeleton, agent skill, 5-minute git sync with a secret filter and a link check, `setup.sh` (Linux, systemd).
- Repo handling: `ship` with a per-repo auto-merge policy and a `.ship-check` gate; the agent guard blocks a direct
  push, pull request, merge and repo change.
- Daily brief at 07:00 (`vault-brief`), for any agent with a one-shot command, pinned to the vault folder.
- Agents: Claude Code and OpenCode checked in real runs (the guard blocked a real push, and let it through without the
  guard; the brief ran from the systemd unit). Codex, Gemini CLI, Cursor and Copilot CLI: manual steps in the README,
  untested.

Checks: `tests/test.sh` and `tests/test-ship.sh` (offline, throwaway HOME, stub `gh`); `tests/test-systemd.sh` opt-in
under the real user systemd.

## Open

1. Installers and real-run checks for Codex, Gemini CLI, Cursor and Copilot CLI.
2. macOS and Windows: the timers use systemd user units today.
