# `--loop`: every remaining batch, one landing

`/kit:spec implement <name> --loop` runs each remaining batch through the stages below, each agent in a fresh
context, then lands once. project.md "Loop" supplies the gate command, the test lock, any extra reviewer and any
extra briefing lines; if it says "not used", say so and stop.

## The orchestrator's role

You do not implement batches: you read `spec.md`, `tasks.md`, git, gate output and the subagents' reports, and
decide. Your context has to last the whole spec, so open a source file only for a fix you make yourself.

- **The briefing.** Each subagent starts with nothing but your prompt: the capability, the rules and traps that bite
  in this batch (quoted), what earlier batches decided, where the risk is and what done means.
- **Judgement on findings: triage before any fix.** A gate failure is always fixed. A finding that contradicts
  `spec.md` is dropped. Every other finding is **fix now** when it breaks a criterion, blocks a later batch's
  `Depends:` or `Files:`, or loses money, data or security; otherwise it goes to the backlog with its reason and opens
  no round, whatever its label. Each decision goes in the Session Log row.
- **Who fixes it.** A fix subagent costs about a batch. Fix it yourself when every finding of the round is mechanical
  and located: it names the file and the change, touches at most two files and about twenty lines, and needs no
  investigation. Otherwise one fix subagent takes the whole round, small findings included.

## Preconditions

Stop and name the missing step if any fails:

- `spec.md` and `tasks.md` both carry a `reviewed` seal, and `approved` when project.md "Approval" requires it.
- A `[UI]` spec has `## Chosen design` filled with the owner's own pick, on autopilot too: a pick by the lead session or
  a design critic does not count. Without it the UI batches wait and the others run.
- You are in the spec's worktree on its branch, `git status --porcelain` is empty, and its dependencies are installed.
- The session can edit, build, test and commit without a permission prompt; the first prompt stalls an unwatched loop.
- Pre-flight answered: one message listed every blocker and open question for all remaining batches (approvals such
  as a breaking contract or a changed test assertion, missing access or remotes, spec ambiguity, external writes the
  user must allow: remote, MR, ticket text). Each question carries a reversible default the loop builds on, marked
  `owner-review` in the Session Log; the loop waits only for what no default stands in for: a design pick, a
  purchase, a credential, an external write, cutting what the spec promises.

After pre-flight the loop runs to the end without check-ins: a choice no rule reserves is decided, logged and stated in
the MR. A blocker parks only its batch (Outcomes); the loop ends early only when no batch its `Depends:` allows is left.

## Stages, per batch

For each batch with an unchecked criterion, in order. `BASE` is `HEAD` when the batch starts, and stays
that commit when the batch runs as several sessions: a test an earlier session of the same batch wrote is never locked.

1. **Lock** the tests older than `BASE`, except the `Unlock:` paths: write `.claude/spec-loop.local` (gitignored)
   with `base=<BASE>` and one `unlock=<path>` line per path; the kit's `lock-tests.sh` hook then refuses to remove or
   change a line of an older test (adding lines is free), and `~/claude-kit/plugin/scripts/check-test-integrity.sh <BASE> [unlocked ...]` joins the gate.
   Test paths: project `.claude/spec.env` when the defaults miss. First, one `haiku` search
   subagent lists every locked test that names a symbol, route, column, message or fixture state the batch changes,
   and every one that sends as invalid a value this batch makes valid (an enum value, type or code it adds); add the
   identifier-only, setup-only and invalid-value ones to the `Unlock:` line now, so the implementer's one stop covers
   only what the search missed.
2. **Implement.** One subagent with the implement briefing.
3. **Verify on disk, not from the prose.** Tree clean; `HEAD` is the reported SHA and is new; every criterion of the
   batch is `[x]`; the Session Log has the batch's row; every test class the batch added is named on its `Verify:`
   line, by project.md "Loop"'s check when it has one.
4. **Independent tests.** A second subagent with the test briefing. It never saw the implementer's session, so its
   oracle can only come from the spec. It looks for defects: passing tests are thrown away, so after `PASS` `HEAD` is
   unchanged and the tree clean, and after `FAIL` the failing tests are the only uncommitted change. The fix commits
   each real one. Skip it for a batch with no new behaviour (renames, moves, docs) and say why in the row.
5. **Gate and review, in parallel.** Only you run the gate (project.md "Loop"), in the background, while one
   subagent runs `kit:review <BASE>` with this spec, plus any extra reviewer project.md "Loop" names (the kit ships
   `kit:code-reviewer`, a criteria-to-tests check of one batch). A batch with a `[UI]` task also gets a rendered check
   in the running app by the agent project.md "Loop" names: the touched screens and one user flow end to end. A
   review with a P0 or P1 is `FAIL <n>`, one with neither is `PASS`, one that could not run is `BLOCKED <reason>`.
   A remote gate (project.md "Gate" names CI): push the spec branch, keep its MR or PR open so the pipeline runs,
   and wait on the pipeline of that exact SHA; every job line counts, as for a local gate.
6. **Next batch** once every gate job passes and no fix-now finding is open, after deleting
   `.claude/spec-loop.local`. Run the full test suite once first after a batch that changed shared configuration or
   test infrastructure, and at least every fourth batch: the batch gate runs only the tests a diff reaches, so an order-dependent leak surfaces nowhere else.

**Outcomes.**

- **`RESULT: STOP`** from the implementer: a locked test that needs only an identifier, import or setup change goes on
  `Unlock:` by you, logged, and the batch is re-briefed. An assertion change or a spec/code contradiction parks the
  batch for the owner, quoted verbatim; the loop continues, and resumes it once the spec is amended and resealed.
- **A failure** (stage 3 mismatch, `TESTS: FAIL`, a failing gate job, a reviewer `FAIL`): judge a failing independent
  test against `spec.md` like any finding. Wait for every stage-5 result, triage, then fix the fix-now findings by
  "Who fixes it". The fix commits on top, keeps older tests locked, is never red, and runs the check that failed
  before committing. Then stage 5 again: the gate always; a reviewer only when the fix changed production logic or a
  test, briefed with the fixed findings and the fix commits alone, so it confirms each fix instead of reviewing a new
  diff. A new finding it reports goes through triage like any other.
- **After every round with a finding,** update the checklist project.md "Loop" names: for each finding no line
  already covers, add or sharpen at most one line, the check the implementer should have run, in the words of a rule
  that applies beyond this batch. Never more than one line per round. The list stays under its cap: a line hit in two
  batches becomes a gate or a project rule and leaves the list; a line no finding needed for ten batches goes.
- **`RESULT: FAILED`:** save the patch to the scratch directory, `git reset --hard <BASE>`, and brief a fresh attempt
  with the error and the patch path.
- **Attempts count per finding, not per round.** A finding still failing after its second fix gets a third on the
  strongest model, briefed to question the design rather than patch the symptom: repeated failure on one finding
  means a wrong design, not a wrong guess. Still failing, or the same gate failing with the same cause in two
  batches: park the batch (Session Log `blocked`, the finding and every attempt), push what is green, and continue
  with the next batch its `Depends:` allows. Stop only when no runnable batch is left.
- **A reviewer `BLOCKED`:** record it in the Session Log row and continue. A `[UI]` criterion that no rendered check
  backs goes back to `[ ]` with `owner-check`; it never stays ticked.

At most eight subagent spawns per batch; one more would park it like a finding past its third fix.

**Parallel batches.** A batch whose `Depends:` batches are all done and whose `Files:` share nothing with a batch in
flight may run its stages in its own worktree, cut from the spec branch HEAD (kit `docs/worktrees.md`). Its
briefing adds: stay inside its `Files:`, append only its own Session Log row. When its stage 6 passes, cherry-pick its
commits onto the spec branch (a Session Log conflict keeps both rows), then run the gate once over every batch picked
since the last gate. At most four workers at once, across all batches.

## The implement briefing

Under 40 lines, in this order:

1. **Mission:** the capability in one sentence, the worktree, branch and `BASE`, and "invoke `kit:spec` and follow
   'One batch' to the letter".
2. **What matters here:** the rules and traps this batch's criteria cite, quoted; the Session Log decisions it depends
   on; the riskiest part and how a wrong approach would show; the path of the checklist project.md "Loop" names.
   Never the whole spec.
3. **Done means:** the batch's criteria and `Verify:` line, quoted.
4. **Fixed constraints,** verbatim, plus project.md "Loop" additions:

```text
- Tests first by kit:tdd, one criterion at a time, each seen failing before its code. Commit them with the code
  that makes them pass, as each criterion turns green, so a session cut off mid-run leaves its work committed; no
  commit is ever red.
- Solve the criterion for every valid input, not the tests' inputs: no branch, constant or lookup that exists to make
  a test pass. A second agent will test the batch with inputs you have not seen.
- A check that compares several fields (a signature's id, action, stage, hash; a role and a unit) gets one test per
  field: delete that field's comparison and exactly that test goes red.
- A test that existed before BASE takes new lines, never a changed or removed one. One that fails means the code is
  wrong or the spec contradicts it. A new case goes into the class that covers the feature, not a new class.
- Existing code is evidence, not authority: copy the pattern the brief names, not the nearest file. A bad shape you
  would copy or work around is fixed first in its own commit, behaviour unchanged; one you do not touch is reported.
- Do not push and do not run the full gate: the orchestrator runs it after you. Do not touch another batch's tasks.
  Never edit spec.md.
- Before your last commit, run in the foreground the batch's Verify line, the test groups of the modules you
  touched, and the lint and type checks of every workspace you changed. The full suite is not yours: the push gate
  runs it once.
- Read the checklist before your first edit and check the diff against every line before your last commit; the
  review should confirm your work, not discover its gaps.
- A run too long for the foreground starts once with run_in_background, and you wait for its completion notice.
  Never write a sleep or until loop that checks a marker file: each check-in spawns another one that never ends.
- A changed shell script's tests pass on both macOS and Linux (CI and WSL) before you commit; on a Mac, run them in
  an `ubuntu` container. BSD and GNU `stat`/`date`/`sed` differ, and macOS hides case-insensitive filename clashes.
- In that last commit, tick the batch's criteria in tasks.md and append its Session Log row, with the decisions and
  blockers the next batch needs.
- If the batch contradicts the code, stop without committing further and report it.
- Reply in at most ten lines: per criterion its test and the command whose output showed it red, then green; what
  you assumed, skipped or did not run. End with exactly one line:
  RESULT: DONE <head sha> | RESULT: STOP <one paragraph> | RESULT: FAILED <gate>: <first error line>
```

## The test briefing

The worktree, `BASE`, the batch's criteria and the rules they cite, quoted, then verbatim:

```text
You look for defects in a batch another agent implemented. Your value is that you have not seen how it was written,
so keep it that way: read `git diff <BASE> --stat`, then only the public signatures, endpoints and DTOs the batch
added. Do not read method bodies or the implementer's tests.
- Try the inputs each criterion implies but its examples do not show, and one realistic flow across the criteria.
  Every expected value is a literal from the criterion or rule.
- Write them in the test class that already covers the feature, on the project's base class.
- Never change production code, and commit nothing.
- Delete every test that passes: it found no defect. Leave a failing one uncommitted and report the criterion, the
  expected value with its source, and the actual value.
Reply in at most ten lines, ending with exactly one line: TESTS: PASS <head sha> | TESTS: FAIL <n>
```

## The fix briefing

The findings verbatim, each with what the reports say of its cause, then:

```text
Fix exactly these findings, nothing else, in new commits on top, each by kit:debug: first a test that goes red on
exactly that finding, then its cause, then one change that turns it green. Tests from before BASE stay locked. A
finding you believe is wrong: do not fix it, explain why in one line. Do not run the full gate; the orchestrator runs it after
you. Run the Verify line, lint and type checks in the foreground before committing.
Reply in at most ten lines, ending with RESULT: DONE <head sha> or RESULT: FAILED <gate>: <first error line>.
```

## After the last batch

1. **Clean up once.** One subagent reads the branch's whole diff for what no single batch shows: two ways to do one job,
   near-copies, dead code, comments `rules/code.md` rejects. Behaviour and tests stay, lines may only fall, each fix
   commits alone. Finding nothing is a result.
2. **The full gate once** on the whole branch (project.md "Landing"). A failure: one fix subagent with the failing
   job's log, then the gate again. The same job failing twice: stop and report.
3. **Land** per project.md "Landing".
4. **Report:** batches done, commits, every verdict and how many fix rounds each batch needed, findings dropped and
   why, the gate result, and every failure-log row added.
