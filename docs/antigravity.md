# Antigravity (`agy`) workers

Claude plans, briefs, checks, commits and reviews; `agy -p` implements one written spec batch in its own worktree. Checked on
`agy` 1.6.6, Linux, 2026-12-30.

## Setup

- Sign in with `agy login --no-browser`: the user opens the link and gives the code. Never print, copy or commit the token.
- No keyring (a container): set `AGY_CLI_FORCE_FILE_TOKEN_STORAGE=1`, for the login and every run. The token goes with the
  container.
- A network allowlist needs `antigravity.google` and `antigravity-cli-auto-updater-974169037036.us-central1.run.app`.
- First start asks to share data with Google: leave the box empty. `/config` shows "Enable Telemetry" and "Use AI Credits": both off.
- `agy models` lists the exact names, `agy usage` the weekly and five-hour limits. Gemini and Claude models have separate limits.

## Rules and skills

`agy` reads `AGENTS.md` and ignores `CLAUDE.md`: a project's `AGENTS.md` points to its rules and to the kit's, copying none. Claude
hooks do not run there, so the batch gate and the review catch what a hook would have.

## Running one

- `--mode accept-edits` with `toolPermission: "proceed-in-sandbox"` and `enableTerminalSandbox: true`, passed by `--settings`. The
  sandbox writes only to the worktree and temp folders, has no network and hides other paths; grant what it must read (kit, Node)
  with `read_file(<absolute path>)`.
- Never `--dangerously-skip-permissions`, and no list of allowed commands instead of the sandbox: a refused command ends the run.
- `agy` exits 0 with "SUCCESS" and an empty answer when a tool was refused: require a last line `RESULT: DONE` and read the diff.
- A command that never ends holds the run until your own timeout; give each brief test commands that exit.
- `git` only reads there (`status`, `diff`, `log`, `show`): name those in the brief; the orchestrator commits. A run ended by a
  refusal goes on with `--conversation <id>`, the id from its stream.
- Ask for proof per criterion, never per test: switch the behaviour off, name the test that went red. Asked to "prove each test", a
  worker left six behaviours unguarded (2026-12-30). Give this pass to a second, fresh worker that sees the criteria, not the author's report.
- Keep a run short: users report that Gemini 4 Neon drops rules in long runs. Google's default for coding is thinking level `high`.
- The worker's "tests pass" is a claim: rerun them. Two failures on one batch: a Claude worker takes it.
