# Gates

How the kit's hooks and CI gates work. The rules they enforce are in the kit `CLAUDE.md`.

## Why hooks instead of prose

The comment rules are in the global rules, and a model under pressure to finish writes
`// Step 1:` anyway. The gate makes the cheap path the correct one.

## Scripted edits

`scripted-edits.py` runs around every Bash call. `sed` and `.replace()` report success while changing nothing, and
`/rewind` does not restore a file that only Bash changed, so the hook makes a scripted edit visible and reversible
instead of blocking it.

- **Before** a command that looks like a scripted edit (in-place `sed` or `perl`, an interpreter that writes, a redirect
  over an existing file), it stores the work tree, untracked files included, as a git tree built in a copy of the index.
  The real index, branch and stash stay untouched.
- **After** it, the model reads which files changed, "0 files changed" when none did, any file left empty, and the
  `git restore --source=<tree>` command that undoes it. Git prunes an unreferenced tree after about two weeks.
- **Denied:** a recognised overwrite of an existing file git cannot restore, outside a repository or ignored. Scratch
  paths and `/dev` pass, and so does a log rewritten by the tool that produced it.
- **Not seen:** `mv`, `cp`, `rm`, `truncate`, and a script file outside scratch. A change another session makes during
  the command appears in the report too.

## The hand-typed sandbox gate

`hand-typed-gate.sh` denies Write, Edit and MultiEdit on a code file (`.java .kt .kts .py .go .ts .tsx .js .sql`)
under any directory holding a `.hand-typed` file. The owner creates that file in a learning project; deleting it lifts
the gate. The rule it enforces: `rules/hand-typed.md`.

## The session-state gate

`session-state-gate.sh` runs on Stop. It blocks a final message that links a desktop session (`[title](#local_<id>)`)
when nothing in the same turn read that session: `list_sessions` or `start_session` covers every link, `list_events` or
`get_session` covers its own, and a prompt that is the session's own report covers its sender. It blocks once per stop
and allows when it cannot judge (no `python3`, no transcript). It cannot tell a state claim from a plain pointer, so a
pointer costs one extra read. A cloud session, or one named without a link, is not checked. Cases: `test/session-state.sh`.

## The no-slop gate

`no-slop.sh` mechanically enforces the "Code" comment and naming rules from the kit `CLAUDE.md` and the UI defaults
listed under Rules.

| Mode | Use |
|---|---|
| no arguments | PreToolUse hook on Write, Edit and MultiEdit. Reads the event on stdin and denies with the violations and the false-positive escape text |
| `--diff <base>` | Checks lines added in `<base>...HEAD`. `--staged` adds the index. Exit 1 on any violation |
| `--tree [--ceiling N]` | Checks every tracked file. With a ceiling: exit 1 above it, and a note to lower it when the count has fallen |

A deny is printed as JSON on stdout with exit 0, the form the hooks documentation names for structured control:
"Exit 0 means success, and is the intended exit code when you print JSON for structured control."

Hook mode judges only lines the edit adds. A line carried over verbatim from `old_string` (or from the file on disk, for a
Write over an existing file) is inherited debt and never blocks; a line the edit touches is new text and does.
A run-cap violation counts when its run contains an added line.

### Rules

`step-narration`, `banner`, `section-label`, `signature-echo`, `todo-anchor`, `run-cap` (3 lines of `//` `#` `--`, 3 in a
block or docstring, delimiter-only lines not counted), `width` (120 characters), `changelog`, `roadmap`, `incident` (`бы`/`would` plus an HTTP status), `commented-out-code`, `ticket-id`
(config only), `go-package-doc`, `banned-name`, and from config `banned-term` and `md-em-dash`. Markdown runs
`changelog` plus the two config rules. `step-narration` and `changelog` also catch the Russian forms (`Шаг 1`,
`1. Проверяем`, `сначала … затем`, `теперь`, `удалено 2026-…`). Spring `application*.y(a)ml` may carry divider lines
between sections; other yaml may not. `hint_for` in the script gives the fix for each.

UI files (`tsx jsx ts js css scss html vue svelte astro`, comment lines skipped) also get the mechanical half of the
`frontend-design` skill's defaults list: `ui-glass` (backdrop blur over 4px outside a dialog `::backdrop`), `ui-glow`
(zero-offset shadow blurred 8px or more, coloured shadow utilities), `ui-side-stripe` (start or left border of 2px or
more, except near a `blockquote`), `ui-gradient-text`, `ui-purple-gradient`, `ui-elastic-easing` (a cubic-bezier y
outside 0..1, back/elastic/bounce eases). Layout and type defaults need judgement and stay with the skill's critique.

### Per-project config

`<root>/.claude/comment-rules`, `key=value` lines, `#` comments. Parsed with sed, never sourced.

```
ticket_regex=\b(BR|PL)-[0-9]+\b
exempt=docs/specs/* corpus/**
todo_anchor=docs/backlog/
ui_allow=ui-glass
ticket_scope=all
banned_terms=<ERE>
md_em_dash=deny
commit_max_subject=72
```

`exempt` globs are relative to the root; `**` means `*`. `todo_anchor` makes `TODO(docs/backlog/<file>.md#<item>): <what>`
the only allowed form. `ui_allow` turns off the listed `ui-*` rules for a project whose design system chose that look.
`ticket_scope=all` checks `ticket_regex` on every added code line (strings, identifiers, test names), not only
comments; Markdown stays unchecked. `banned_terms` is matched case-insensitively on every added line of any scanned
file, Cyrillic included under a UTF-8 locale (Latin only without one). `md_em_dash=deny` bans `—` in Markdown prose
outside fences; a dash quoted alone (`«—»`, `"—"`, `` `—` ``) is a citation. `commit_max_subject` is read by
`commit-command.sh`, the Bash hook that checks a `git commit` message before it runs (0 = no cap). Fixture configs
live in `test/fixtures/<name>.rules`.
Always exempt: any `CLAUDE.md`, and in this repo the script itself, `plugin/false-positives.md`
and `test/fixtures/`.
For experiments, `--config <file>` or `NO_SLOP_CONFIG` replaces the config file.

### CI

```yaml
- uses: actions/checkout@<sha>
  with:
    fetch-depth: 0
- uses: Atabek04/claude-kit/hygiene@<sha>
  with:
    mode: diff
```

Pin both by SHA. The checkout needs `fetch-depth: 0` so `<base>...HEAD` has a merge base. `mode: tree` takes `ceiling`.

## False positives

A false positive is a bug in the gate and is fixed the same day, not queued. Three moves are legitimate when the gate
fires: fix the code, fix the gate, or tell the user. Rephrasing around the pattern is not one of them, and neither is
disabling the hook.

To fix the gate: narrow the pattern in `no-slop.sh` until it stops misfiring without losing the case it was written for,
add an allow and a deny case to `test/fixtures/cases.txt`, and add a row to `plugin/false-positives.md` saying what was
done.

## Tests

```bash
bash test/run.sh
```

Runs the cases through the real hook entry point (`#!/bin/bash`, so macOS bash 3.2), then `--tree` and `--diff` against
throwaway repos. CI also runs `shellcheck -S warning` and `actionlint`.
