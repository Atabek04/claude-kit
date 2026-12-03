# Plan mode: format and risk rubric

A plan is executable without re-derivation and skimmable in 30 seconds: one lead stat, one row per test, a short
close. A section that restates the table is cut.

## File format

`docs/testplans/<YYYY-MM-DD>-<target-slug>.md`:

```markdown
# Test plan: <target>

**Date:** <YYYY-MM-DD> · **Coverage now:** <BR>% branch / <LN>% line · **Gap focus:** <N> classes, <M> uncovered
branches → <K> planned tests · **P0:** <count, or "none: invariants covered in <sibling package>">
**Source:** coverage report, checked against the test tree <+ the merged test audit>

## Gaps → tests

| # | Class | Uncovered branch / method | Risk | Type | Edge cases to hit | Expected source | Priority |
|---|-------|---------------------------|------|------|-------------------|-----------------|----------|
| 1 | OrderService | `reserve()`: stock reaches zero | high | concurrency | 0, 1, capacity, capacity+1 racers | rules/orders.md § Stock | P1 |
| 2 | RetryPolicy | `next()`: max attempts reached | medium | unit | max-1, max, max+1 | `RetryProperties.maxAttempts` | P2 |

## Skip: not worth a test

- `ShopProperties`: config holder, no branching.

## Summary

<2-3 sentences: what the plan closes, which invariants it targets, and the handoff
"Run `/kit:testgen write docs/testplans/<file>.md` in a fresh session.">
```

## Columns

- **Uncovered branch / method:** the conditional or method the report shows missed, in code terms, never "75%".
  A vague row produces a happy-path test.
- **Type:** `unit` (mocks, no app context), `integration` (real DB, real migrations), `concurrency` (racing threads).
  Pure logic → unit; real SQL, an atomic update or the schema → integration; a lost-update surface → concurrency.
- **Edge cases to hit:** the values that force the branch: empty, null, zero, max, off-by-one, a breaker open, a
  duplicate. This column keeps the write session off the golden path.
- **Expected source:** where the asserted value comes from: a rule doc or `CLAUDE.md` invariant, a declared config
  contract, or `spec silent → <domain invariant>`. Never "the code". Mostly "spec silent" = the docs lag the code: say
  so in the summary, it is a finding for the owner.
- **Priority:** P0, a load-bearing invariant with no test anywhere; P1, an untested error or branch on a high-risk
  path; P2, rare paths and low-risk branches. No P0 → say why in the lead line.

## Risk rubric

- **high:** the project's high-risk paths (`.claude/review/risk.md`, the `CLAUDE.md` invariants), anything concurrent,
  money, access control, audit and state transitions that must not be lost.
- **medium:** validation and error paths, status guards, time zone and expiry logic, mapping with branches.
- **low:** config holders, trivial getters, pass-through delegates: cover only if cheap, else skip and say so.

## Row granularity

One row = one test's worth of behaviour. A feature path spanning four methods with one shared setup is one row; if it
needs more than one test, put the count in Type (`integration ×2`) so the lead stat stays honest. One method's true
and false sides are one row, not two.
