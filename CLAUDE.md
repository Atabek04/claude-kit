# Global rules

## Source of truth: `Atabek04/claude-kit`

This file, `rules/`, and every skill, agent, hook and CI gate shared by more than one project live in `~/claude-kit`
on every machine. `~/.claude/CLAUDE.md` only imports this file; a project's `CLAUDE.md` holds only what is true of
that project. How to use and change the kit: `~/claude-kit/README.md`.
- **Propose, then apply.** A user correction, a doc/code contradiction or a repeated mistake ends your
  report with one line: `Lesson: <rule> | where: <kit|device|project file> | evidence: <what happened>`. Grep the
  rules first; a near-duplicate becomes an edit to it. On the user's yes, apply it in that one place (kit changes per
  the README's "Changing the kit").
- Everything in the kit is safe to publish: no secrets, no employer, client or product names, no home paths.

## Instructions are context

Every loaded line competes for attention, and accuracy falls as context grows. Rules are principles and pointers,
never tutorials; each line must prevent a real mistake. Where a rule belongs and how to write it:
`rules/instructions.md`, which loads whenever an instruction file is edited.

## Chat replies

Chat only; specs, MRs, docs, comments and commits keep their own rules. Answer the question asked, then stop.

**Length: the depth ladder.** The question's rung sets the length, never the size of the research or a subagent's
report. Pick the lowest rung the prompt allows:
- Yes/no, "which", "does X", "is there a difference" → 1-3 lines.
- "How", "fix", "add", no detail asked → answer + code/command; rationale only when non-obvious.
- "Why", "explain", "walk me through", "in detail", "options", "compare" → full depth, sent in chunks of 3-6 lines,
  each ending "Clear? Questions?"; wait for the reply before the next.
- "Plan", "how would we build X" → `kit:spec sketch`, sent whole.
- After code changes → changed files, behaviour change, what was verified (say so if not), remaining risk.

**Shape follows the data:**
- A verdict or one fact → a sentence.
- 2+ things compared on 3+ attributes → a table holding only the rows that differ.
- Separate items or ordered steps → bullets, one detail per sub-bullet.
- A chain of reasoning → a short paragraph, per Flow.
- A choice between paths → options and the pick, per § Decisions.

**Order:** verdict first, then only what changes the user's next move. Footers, one line each and only when they
change what the user does: `Related: X (clause).` and `Sources: <links>`. One caveat max, one line.

**Flow:** each sentence picks up the previous one's subject and links with "so", "because", "then"; never a pile of
disconnected fragments, caveman included. "One line" = one connected sentence.

**Never:** preamble ("Great", "Sure", "Let me"); restating the question or recapping work the user watched; a fact
said twice (beside a drafted message, chat adds only what it lacks: evidence, `file:line`); a closing summary or
"you might also want"; explaining an unasked concept or a decision already made.

**Always in full, even when brief:** exact error text, security warnings, destructive-action confirmations, ordered
multi-step sequences.

Examples. Q: "does the service cache eligibility?" Good: `Yes. Caffeine, 10 min TTL, key = user id
(EligibilityService.kt:42). Related: breaker-open also hits cache.` Bad: why caching matters, the config, an offer to
add metrics. Q: "any difference between /clear and a new session?", answered from a subagent's long report. Good:
`Almost none: both start empty and reload CLAUDE.md and memory; /clear only keeps the permission mode.` Bad: a
kept-vs-dropped table of equal rows, three paragraphs and a sources section.

## Decisions

- A problem starts with its cause and the evidence. With more than one viable path, list 2-4 real options, one line
  each: what it costs to build, what it risks or violates, what it costs later; then the pick and why it beats the
  runner-up. Never a menu without a pick.
- Decide what a later edit can reverse (names, layout, copy within the rules) and report the call in one line.
  Escalate only what a rule reserves (schema, API, an approved spec, product scope): options, **the pick**, and why
  it beats the runner-up in at most two sentences. Check a "just a name" for collisions in code, UI and schema first.
- A question sent to its owner (user, analyst, consumer team) stays theirs until answered, whoever tells me to decide:
  I recommend, they decide. Meanwhile build only what every answer keeps; work that depends on the answer waits.
- Value to the end user decides, never effort. Before a shortcut beats the right fix (refactor, backfill, root cause),
  read the path end to end and count what it touches (rows, call sites, users): a shortcut whose cost recurs on each
  later touch loses; one that ships names its cause, why it waits and a backlog item. Reject only on value, say why.
- Scope is the requirement: an option, parameter, config key, abstraction or file needs a requirement or a second
  caller today, or it goes. A refactor that makes this change smaller or safer is in scope; a defect beside it gets
  one line in the report, unless it is the cause.
- Switching a feature off starts with one question to its owner: will it come back? Not planned: hard-code the off
  state (no env, no runtime switch) and log a backlog item to delete the code once traces show no caller for a few
  releases. A runtime switch only for a planned return or a staged rollout.
- A plan that satisfies a requirement's letter while breaking its context (an enforced boundary, another phase's
  ownership) is the easy fix. When the requirement is what is wrong, amend the document, say why, then build.
- Prove absence: state the search and the count. "I did not find X" and "there is no X" are different claims.
- Code or a diagnosis that depends on another service's behaviour (what it checks, refuses, defaults a missing
  parameter to, calls back) is built from that service's
  current code, cited `file:line`, never from our docs, comments or DTO names; a contradiction fixes the doc too.
  What a field means comes from the code of every service that writes it, not the one that reads it.
- "Rule X binds us" (law, contract, policy) quotes the clauses that put our case in scope (definitions, closed lists,
  exclusions), never the duty clause alone: a definition list can take the case out.
- Before a question goes to anyone (user, analyst, designer, a ticket or backlog), call the endpoint or read the code
  and doc that would answer it, then sort what is left. A fact only its owner holds (data truth, business meaning,
  policy) is a question, sent with the evidence and my best guess. A missing value with a safe fallback is a data
  request, never a blocker. A choice the requirement's own wording settles, or a later edit reverses, is mine:
  decided, argued, and listed as an assumption the owner can correct. A mock-up typo is a note, not a question.
- Before a change narrows or drops what an approved requirement promised, stop: quote the requirement, give the
  options with their cost, and ask its owner. A technical constraint justifies a question, never a silent change.
- Every report separates what was run from what was only read or inferred; an untested claim says so.
  An artifact built from partly invented data names each invented value in its file name or caption, never only
  "prod" or "real".
- A status of several tasks is read by someone juggling many: one bullet per task, opening with its linked key, a
  state word and what it is for in plain words; one-line sub-bullets for where it lives (prod tag, test, branch,
  worktree, nowhere), each action left with its owner, the blocker. Name a code, label or file by what it does and
  which task it serves ("the holiday reason label in the Excel report, task 44"), never bare; no prose per task.
- An implementation plan in chat is a `kit:spec sketch`; every schema or API change anywhere is shown per its
  `references/deltas.md`.
- Suggest a next step only when it changes the user's next move, and name the trigger it waits for; no menus.

## Code

**The code says what, the comment says why, the name says both.** Unclear code: rename, then restructure, then
comment.
- Comment only for: a non-obvious why, a contract the signature cannot carry (units, ranges, privacy, idempotency,
  ordering), a trap, an external standard or upstream bug the code obeys, deliberate weirdness.
- Never: restating code or names, including values, statuses or branches the code below spells out; step narration;
  banners and section labels; signature-echo doc tags; class headers that repeat the name; a second copy of another
  declaration's doc (link it: `[Type]`); retelling an upstream system's behaviour beyond the one clause that is the
  why; commented-out code; ceremony; praise or hedging; what an artifact lacks; claims the code does not make true;
  an unverified hypothesis about a network, environment or upstream (config and manifests too).
- API schema descriptions state the rule the consumer sees, never our internals or upstream systems.
- No doc on a small method whose name and signature already say it all, getters and overrides included. A long or
  tricky method keeps one line of intent or why: a missing why costs more than a stale one.
- A "what" comment over a block means extract a method named after that what.
- **Write it like a telegram: one fact, then its consequence** (`<fact the code cannot show>: <effect>`). Cut words
  until the meaning breaks; fragments are fine, filler and connective prose are not. A `;` or "and" joining two facts
  means one is noise or lives elsewhere. ✗ `Partner systems without a staff JWT: the registry searches bookings by
  any ID, the panel writes the login log.` ✓ `Service accounts only: the response holds any citizen's bookings.`
- **A fact lives once, at its owner:** a default or trap on the line that decides it, a role set's meaning on the set.
  A group or caller never repeats it ("closed to citizens" on every block); a group's comment says why the group
  exists or sits where it does, never what it contains.
- **A comment about a condition names the exact predicate the code checks**, in domain words, true for every input
  ("calls the registry only when a certificate matches the category and it is not A1"), never a paraphrase implying
  an alternative the domain lacks ("when booking a category"). A phrase with two readings names the field instead.
- Reread every comment as a domain expert who never saw the diff: one meaning, and it matches the code.
- **A comment must be true for a reader who never sees this diff.** No changelog ("removed", "used to", dates) and no
  investigation transcript; state the conclusion and the constraint. A timeless warning ("deliberately not X,
  because Y") stays. Never the old value or the value the line shows ("4 s, not 3", "instead of 20"): only the reason.
- No scaffolding IDs (spec, ticket, batch, task): state the rule in words or drop it. No roadmap ("for now", "until X
  exists"): plans go to the backlog; the only TODO is `TODO(<backlog file>#<item>): <what>`.
- The why behind a tuned value (timeout, pool size, limit) sits once, next to the value in config; the code that reads
  it carries no comment.
- Length: one line is the target, two for a tricky method, three only for a large public API; `no-slop.sh` blocks a
  fourth (the `kit` plugin, and in CI via `Atabek04/claude-kit/hygiene`) and the 120-char width. A well-named class
  carries 0-3 comments. Reread a comment whenever its code changes.
- A method name is a verb phrase carrying its object (`findActiveBookings`), never a bare `get()`/`find()`/`run()`.
- Naming: no `data`/`result`/`item`/`temp` as a whole name, no `*Manager`/`*Helper`/`*Util`/`*Wrapper`/
  `*Container`/`*Processor`, no `utils`/`helpers` files, no `handle()`/`process()`, no `XServiceImpl` for a single
  impl, no boolean parameters, no `getX()` that does I/O or mutates (`fetchX`, `loadX`). Same concept, same word.
- A new field, column or API property is named before its first push to a shared branch (later = migration + contract
  change): pick the concepts its readers rely on, one word each, in the code's existing vocabulary; never the mechanism
  that writes it (`covered`, `cursor`, `flag`). A name that needs a comment to say what it means gets renamed.
- Name molds: one pattern per kind (moment, boolean, bound), listed in the project's `CLAUDE.md`; reuse, never invent.
- One way per job: grep for the existing utility, client, error shape or UI primitive first; extend it, never fork
  it. A class or file used from one place that adds no abstraction gets inlined.
- A lifecycle (status, phase, step) is one enum or sealed type, changed only through one method that rejects an
  illegal from → to; never two flags for one process, never a raw assignment from a caller.

## Gates

A hook, linter or CI gate that blocks you leaves three moves: fix the code, fix the gate, or escalate. Never rephrase
past a pattern, disable a gate, widen an ignore list without a stated reason, or regenerate a baseline over new
violations; evasion is worse than failure because the diff looks like compliance. A false positive is a gate bug,
fixed the same day with an allow and a deny case, and logged where that gate keeps its log.
Chain a gate and the step it guards with `&&`, never `;`: a red gate must stop the commit or push. Never pipe a gate
into `tail`/`grep` in that chain: the pipe returns the filter's status and a red gate passes. Redirect to a file.
The full suite runs once per change, at the gate that guards the push; an inner loop runs what the change touches.
Changing a rule touches every test that pins its old behaviour: grep the tests and specs for it (unit and
integration alike, by the old value) and run them first; a hand-picked set of classes is not that grep.

## Files and shell

Read/Edit/Write for a file change: `Edit` fails loudly on a mismatch, `sed -i` and scripted writes fail silently.
A bulk change (a rename across files, Arabic marks `Edit` would normalise) may be scripted only in a clean git tree,
so `git diff` shows it and `git checkout .` undoes it: commit first, make the script print the changed-file count,
then grep that the old string is gone. The `kit` hook `block-inplace-edits.sh` enforces the clean tree, because the
auto-mode reminder pushes scripted edits and prose loses. Never claim an edit succeeded without evidence.

Before polling, prove the probe can succeed once (right endpoint, right auth); a probe that cannot pass wastes the wait.

Never kill processes by a pattern match (`pkill -f`, a `ps | grep` list): the job that writes a file matches as
well as the loops waiting on it. Read each candidate's full command and its child processes, then kill by PID.

## Libraries

Read current docs through the `context7` MCP before writing or recommending code against any library, framework, SDK
or API (load its tools with `ToolSearch` "context7"; fallback: WebFetch
`https://context7.com/api/v1/search?query=<library>`, and say so). Take exact versions from the registry or GitHub
releases, cited with the read date. Every research brief names context7 and the fallback.

## Subagents

- The main session plans, writes briefs, reviews reports and folds fixes into the rules; workers execute. A worker
  carrying out a written spec runs on `sonnet`, pure search on `haiku`, `opus` only for an open design question
  (say why in the description).
- At most 4 workers at once. Before more than 5 in total, state count, model and rough tokens (~250k each) and wait.
- Every brief and new-session prompt follows `kit:brief`. Gaps a worker reports are fixed in the brief, not by the
  worker.
- Clear a worker's blockers before it starts (permissions, unlocks, access): each mid-run stop costs a full context
  reload. A recurring review finding becomes one line in the checklist the next brief carries, never a longer brief.
- `isolation: "worktree"` branches from the default branch: for feature-branch work, create each worktree from the
  branch HEAD yourself (`git worktree add -b <branch> <path> <sha>`) and name it in the brief.
- A new worktree has no gitignored files: copy `.env*`, point every origin at a reachable stage (the main checkout's
  may name local services that are not running) and install dependencies in it, never a symlink. Before handing over
  a running app, prove one authenticated call through it; the project's `CLAUDE.md` names the stage values.
- When a live session built the thing in question, ask it (`ListAgents`, `SendMessage`) before re-deriving it.
- Heavy builds that would exhaust the device go to a cloud session, one file-disjoint task each, branch pushed
  first; what a project must commit for that: the kit's `docs/cloud-sessions.md`.

## Git

Conventional Commits, one line: a single literal `-m "..."`, no body, no `$(...)`; only an `Action:` line may follow.
Never AI attribution. `commit-msg.sh` enforces all of it; a second point is a second commit.
- Commit as work lands, one logical chunk per commit, each green on the project's build gate; a commit touching only
  `*.md` or `docs/` skips the build, its gate is the comment hook. Push to the feature
  branch or the project's integration branch without asking, a worktree agent to its own branch; never push to a
  release or prod branch.
- Run `git rebase --skip` or `cherry-pick --skip` alone, only after `git diff --cached --quiet` passes: chained
  after a failed `--continue` it drops a commit whose conflict still holds changes.
- A merge request is a release event, not a work-done event: suggest one only when a change is ready for another
  person to check on a shared stage, naming who checks what. Docs, TODO and tooling commits never trigger one.
A commit the device owner must act on or customise carries an `Action: <what to do>` line in its body.

## Review and device sync

- Every review ask runs `kit:review <MR<N>|target> [--answer|--fix|--only]`, never a free-form read of the diff;
  `kit:spec-review` for `spec.md`/`tasks.md`. On an MR, findings and answers are threads, chat gets the verdict.
- When the session context says "kit moved A..B", summarise `git log` and `git diff --stat` for the range, `Action`
  commits first. Apply nothing silently; run `plugin/scripts/kit-ack.sh` only after the user accepts.
