# BontaFlow Business AI

An Obsidian vault as the hub of a business that AI agents help run. The vault holds how the business works:
goals, offers, clients, rules, and every owner decision and approval. Agents read it before each task and write
decisions back to it. A timer keeps it synced to a private git remote, so cloud agents and other machines see the
same state.

## What you get

- **Vault skeleton** (`template/vault/`): `Home.md` (the map agents start from), one hub per goal, `AGENTS.md`
  (the rules agents follow), a Decision log and an Approval log, a link checker (`.tools/check-links.ts`) and a
  git-ignored `Personal/` folder that never leaves your computer.
- **Agent skill** (`template/skill/`): tells the agent where the vault is and how to use it.
- **Timed sync** (`bin/vault-sync`, `systemd/` on Linux, `launchd/` on macOS): every 5 minutes it commits, rebases on the remote and pushes,
  then checks the links. It refuses to commit obvious secrets (API keys, private keys, passwords), and it stops
  with a desktop notice on a conflict instead of overwriting anything.
- **Daily brief** (`bin/vault-brief`): every morning at 07:00 the agent reads the vault and writes `Today.md`:
  the one thing that moves the main goal, what waits for you, what changed, what is stuck.
- **Repo handling** (`bin/ship`, `hooks/guard-git.ts`): your agent cannot push, open or merge pull requests
  directly; a Claude Code hook blocks it. Changes go through `ship`: `ship` pushes and opens the pull request,
  `ship --auto` also merges when every changed file is inside the repo's line in
  `~/.config/business-ai/ship-policy`, `ship --merge` merges what you approved. A `.ship-check` file in a repo
  holds the check that must pass first. Reviews open and merge on GitHub (`gh`, signed in) and on GitLab
  (`glab`, for hosts with "gitlab" in the name: merge requests). On any other host, or without the matching CLI,
  `ship` only pushes, prints where to open the review and exits 4. The hook and OpenCode's rules also block
  `glab mr create`, `merge` and `close`.

## Requirements

Linux with systemd (user timers) or macOS (launchd user agents; the system bash 3.2 and BSD tools are enough),
`git`, Node.js 22.18 or later, Obsidian, and `gh` (signed in) for `ship`.

The hook, the link check and the setup helpers are TypeScript files that Node runs directly, with no build step
(type stripping). That needs Node 22.18 or later on the 22 line, or 23.6 or later; Node 23.0 to 23.5 and anything
before 22.18 cannot run them, and setup stops with a message there. Checked by running them on 22.17.1 (fails),
22.18.0, 23.5.0 (fails), 23.6.0, 24.0.0 and 26; 23.6 to 24.0 work but print an experimental-feature warning on
stderr. Setup writes Node's folder into both timers' PATH (the link check and the agent's guard hook run on it): if you move or remove that Node (for example a
version manager upgrade), run setup again.

## Agents

`setup.sh --agent NAME` picks the profile: `claude` (default) or `opencode`. Both install the same skill and guard;
`opencode` only changes the daily brief's default command. Any other name installs the vault, the scripts and the
timers, no skill and no guard, and prints the manual steps; its daily brief fails with a notice until you give
`--agent-cmd`. Like `--lang`, give `--agent` again on every rerun. `--agent-cmd` overrides the profile's brief command.

| Agent | Vault skill and rules | Push and merge guard | Daily brief (default command) | Tested |
| --- | --- | --- | --- | --- |
| Claude Code | `~/.claude/skills/business-vault` | PreToolUse hook in `~/.claude/settings.json` | `claude -p` (`--agent claude`, default) | hook and brief: real run (2026-12-17/18), hook again 2026-12-24 |
| OpenCode | reads `~/.claude/skills` and the vault's `AGENTS.md` itself | deny rules in `~/.config/opencode/opencode.json` (added when `opencode` is installed) | `opencode run "$(cat)"` (`--agent opencode`) | deny rules (`git push`, `git -C dir push`, global and project config) and brief: real run; `git push` again 2026-12-24 |
| Others (Codex, Gemini CLI, Cursor, Copilot CLI) | point the agent's rules file at the vault's `AGENTS.md`, or copy the skill into its skills folder | none installed: set the agent's own deny rules for `git push` and `gh pr` by hand | none: set `--agent-cmd` to the agent's one-shot command that reads the prompt on stdin | no |

## Setup

1. Create an **empty, private** repo for your vault on GitHub (or any git host).
2. Run:

   ```bash
   ./setup.sh --vault "$HOME/Documents/My Vault" --remote git@github.com:YOU/your-vault.git
   ```

3. Open the folder in Obsidian, fill in `Home.md` and the hubs.

Leave out `--remote` to keep the vault on this computer only (it is then committed locally, never pushed).
`--lang hu` sets up the vault skeleton, the daily brief and the skill in Hungarian (same files and links, Hungarian
text); the default is `--lang en`. Give `--lang` again when you rerun setup, or the skill is rewritten in English.
`--no-timer` installs everything but does not start the timers. `--no-hook` leaves Claude Code's settings alone.
Setup never changes an existing vault's remote and never writes through a linked skill folder. Running `setup.sh` again keeps an existing vault.

### Moving an earlier install over

Earlier versions ran these scripts with Python (`guard-git.py`, `check-links.py`). After you update this repo, run
`setup.sh` again with your usual options before anything else. The rerun:

- switches the Claude Code hook entry that runs `python3 .../guard-git.py` to `node .../guard-git.ts` in place
  (your other hooks and settings stay; the old file is kept as `settings.json.bak`) and deletes the old
  `~/.local/share/business-ai/guard-git.py`;
- adds `.tools/check-links.ts` to your vault, which the updated sync runs, and rewrites the timer units.

It leaves your notes alone, so two steps are yours: delete `.tools/check-links.py` from the vault, and in the
vault's `AGENTS.md` change `python3 .tools/check-links.py` to `node .tools/check-links.ts`. Until you rerun setup,
the installed Python hook and sync keep working as before; with `--no-hook`, edit the hook entry by hand.

## Windows (WSL2)

Windows is supported through WSL2 with systemd. Setup in WSL stops and prints the fix if systemd is not running.

1. In PowerShell: `wsl --install` (Ubuntu by default), then reopen the Ubuntu terminal.
2. Enable systemd: add `[boot]` and `systemd=true` on two lines to `/etc/wsl.conf`, then run `wsl --shutdown` in
   PowerShell and reopen Ubuntu.
3. Inside WSL, install `git` and Node.js 22.18 or later if missing, and clone this repo into the Linux home (not under `/mnt/c`).
4. Run `./setup.sh --vault DIR` as on Linux. Keep the vault in the Linux home too; open it in Obsidian through
   `\\wsl$\<distro>\...`.

Not yet proven in a real WSL run; see the open issue for the real-run proof.

## Check

```bash
npm ci && node_modules/.bin/tsc -p . && tests/test.sh && tests/test-ship.sh
```

`tsc` type-checks the TypeScript files (dev dependencies only; users need no `npm install`). The suites still
use `python3` for two checks of their own. CI runs the type check and the same two suites on Node 22.18.0, on Linux and macOS for every pull request and push to `main`; on macOS with the system
bash 3.2 and BSD tools, plus `tests/test-launchd.sh`.
Locally it runs setup, the sync, `ship`, the hook and the brief in a throwaway home folder against a local bare repo; your real files are not touched.
`tests/test-systemd.sh` (opt-in) runs the sync and brief services once under your real user systemd,
with two temporary `bai-selftest-*` units that it removes again. `tests/test-launchd.sh` (opt-in, macOS) does the
same under launchd with two temporary `bai-selftest-*` agents in `~/Library/LaunchAgents`.

## Limits

- Linux, macOS and Windows through WSL2 with systemd. Setup prints the detected platform (linux, macos, wsl).
- On macOS the agents `local.business-ai.vault-sync` and `local.business-ai.vault-brief` live in
  `~/Library/LaunchAgents`. Both run at load (login, or a setup rerun), so the brief is also rewritten then; launchd
  runs a 07:00 brief missed during sleep on wake; one missed while the Mac was off runs at the next login.
  Notices use `osascript`; macOS may ask once to allow notifications.
- The secret filter is a pattern list, not a full scanner. Keep secrets out of the vault.
- The guard is a rail, not a lock: it stops an agent from pushing or merging directly, but the agent can still run
  `ship --merge`, or edit the ship policy and its own settings. The rule that `ship --merge` waits for your yes is
  written in the vault's `AGENTS.md`; agents follow it, nothing enforces it. On GitHub, branch protection is the
  real lock.
- OpenCode's deny rules match the command text: `git push` and `git -C dir push` are denied; a push hidden in a
  script or alias is not.

## Licence

MIT, see [LICENSE](LICENSE).
