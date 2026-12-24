# Autonomous improvement loop

A prompt for `/loop` that fixes one small UI or UX defect per iteration with this skill's judgment
(`judgment.md`) and its PDF builder for the final report.

## Why it is shaped this way

- **`loop-state.md` as memory:** each iteration reads a compact state file, not the history, so it never re-finds a
  defect and the context stays small.
- **Stop after 2 empty iterations:** prevents inventing work.
- **A git checkpoint per iteration:** roll back when the live probe fails.
- **Markdown during the loop, the PDF only on request.**
- **The three-bin gate before acting:** only a DEFECT is worth an iteration.
- **Verify with a live probe, never by re-reading the diff:** the author of a fix is biased to accept it.

## Prompt

Fill the brackets from the project's `.claude/ux-review.md`.

```
Improve <app> continuously, ONE small safe change per iteration. Perspectives to rotate: <the project's
roles>, frontend lead, QA. Fix real defects: missing loading, empty or error states, double submits, wrong
status colours, contrast, overflow, dead ends, inconsistent surfaces.

FIRST ITERATION, set up only:
- Create loop-state.md: {found, fixed, verified, dropped, debt} plus a "seen" list.
- Start the app as .claude/ux-review.md says, on a free port. Test data you create is cleaned up in the
  same iteration.
- Read the ux-review skill's references/judgment.md.

EACH ITERATION:
1. Checkpoint: a wip commit on branch loop/auto. The probe fails -> roll back to it.
2. Pick ONE candidate and run the three-bin gate. Only a DEFECT gets the iteration; debt is one line in
   loop-state.md.
3. The smallest change that removes it. No refactors, no new abstractions, no feature work.
4. Verify with a live probe (open the page, click, measure, read the console), not by reading code.
5. A visual change saves before and after screenshots under docs/reviews/assets/loop/.
6. Append the result to loop-state.md.

NEVER: touch <the project's no-touch list: auth, API proxy, generated types, .env>; change the backend;
merge anywhere. One reversible change per iteration.

STOP: after 2 iterations with no new DEFECT (summarise loop-state.md), or after the same error 3 times
(flag it, you are stuck).

TOKENS: screenshots for looks, accessibility snapshots for structure; read loop-state.md, not the history.

ON "the report": run the graduation gate over loop-state.md, write docs/reviews/<date>-loop.pdf.md with a
verdict cover and before/after cards, render it with the skill's scripts/build_report.py.
```

`git diff <integration-branch>...loop/auto` keeps the work reviewable.
