---
name: testgen
description: Plans test coverage from measured gaps (JaCoCo branch data, or the stack's coverage report) weighted by the project's high-risk paths, then writes the tests from that plan. Two modes, run in separate sessions so the writer does not grade its own assumptions. Use for "/kit:testgen plan <target>", "/kit:testgen write <plan>", "plan test coverage", "what tests are we missing", "close the coverage gaps", "cover this class or package", or when a kit:review Tests axis hands off its gaps. Not for deciding the cases of a new feature (kit:test-design, kit:tdd).
---

# Test generation: plan, then write

`kit:review` judges tests and stops; `testgen` builds them from **measured** gaps. Plan and write run in separate
sessions: a model that writes tests and grades them in one context validates its own assumptions.

```
/kit:testgen plan [target]     → docs/testplans/<YYYY-MM-DD>-<target>.md
/kit:testgen write [plan-file] → test sources, green
```

- **target:** a class, a package, or `branch` (diff against the integration branch). Omitted in `plan`: the
  worst-covered classes of the whole project. Omitted in `write`: the newest file under `docs/testplans/`.
- No mode: ask which, the two do different things.

Read first, both modes: `rules/testing.md`, `kit:test-design`, the project's test conventions (`.claude/spec/project.md`
§ Tasks or its testing section, else `CLAUDE.md`), its high-risk paths (`.claude/review/risk.md` and the invariants in
`CLAUDE.md`), and 2-3 existing tests of the same type. Match the suite; never start a parallel style.

## Plan mode

A plan a human skims in 30 seconds and a `write` session runs without re-deriving anything: a table, not a QA essay.
Format and rubric: `references/plan-mode.md`.

1. **Fresh coverage, then a sanity check.** JVM: run the tests so `target/site/jacoco/jacoco.csv` is fresh, then
   `scripts/jacoco-gaps.sh <filter> branch` (this skill's base directory) ranks classes by missed branches. Other
   stacks: the coverage tool's per-file report (`coverage-summary.json`, `coverage json`, `go tool cover -func`).
   Low branch % beside high line % = happy-path-only tests. A class at 0% while its test file exists means a partial
   or failed run: rerun clean before planning; still 0 = a disabled or failing test, which is a finding.
2. **Drill to methods.** `scripts/jacoco-methods.py <Class>` lists the uncovered methods with line numbers. Open the
   code there and name the scenario that takes the missed branch (the error path, the null case, the second thread).
3. **Weight by risk.** Coverage treats every branch alike; the project does not. A gap on a high-risk path is `high`
   and is written first; config holders and pass-through delegates are `low`, usually "skip, not worth a test".
4. **Fold in a test audit** if one exists (`docs/reviews/*tests*`): weak existing tests are gaps too.
5. **Run each row through `kit:test-design`:** grep finds no existing test of that behaviour, the level is the lowest
   that can fail, and no new app context is added. A covered behaviour gets the missing case in its existing class.
6. Write the plan, then offer `/kit:testgen write <plan-file>` in a fresh session.

## Write mode

Tests that fail on broken code, the only kind worth having. Patterns: `references/write-mode.md`.

1. Read the plan, the conventions above and 2-3 tests of the same type.
2. **Expected values from the rule, never the code under test**, in this order: the project's rule docs or a
   `CLAUDE.md` invariant (an open spec while the feature is being built); a declared config contract (a
   `@ConfigurationProperties` default and its doc); last, the domain invariant, said so in the plan row. A value read
   off the implementation mirrors its bugs.
3. **Both sides of every branch the row names**, boundaries explicit (empty, null, zero, max, the `<` / `<=` mutant);
   an error path asserts the error type and the observable state.
4. **The mutation litmus** before a test is done: would it fail if `<` became `<=`, the method returned null or became
   a no-op? If not, strengthen it.
5. Run the new class with the project's `Verify:` command until green. A test not run is a guess.
6. Commit as `test: <what>` in logical chunks; refresh a coverage table only when the plan says so.

## Never

- Pad the plan for the coverage number: a gap not worth a test is listed as skipped, with why.
- A requirement or ticket id in a test name or comment: names describe behaviour.
- A `sleep`, a wall clock or an order assumption on a set: latches and order-free assertions.
