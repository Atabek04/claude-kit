---
name: walkthrough
description: "Guided code walkthrough: traces the whole path first, then explains how a feature works one step per message in execution order, as a principal engineer reads it, naming the file, method and exact lines to open. Use for \"/kit:walkthrough\", \"walk me through the code of X\", \"guide me through the codebase\", \"how does X work in the code\", \"which files do I open to understand X\". Not for a concept without code (kit:teach), a bug (kit:debug) or a review (kit:review)."
argument-hint: "<feature or flow>"
---

# Walkthrough

## Trace it yourself before the first step

- Read the whole path end to end first: entry point (scheduler, controller, consumer) → services → repository or
  SQL → tables. Pin the commit (`git rev-parse --short HEAD`) and name it in step 1: line numbers hold for it only.
- Read as a principal engineer: which invariant each piece protects, what breaks under concurrency, retries or a
  partial failure, which alternative the design rejected. Grep the callers of every method you will explain.
- Docs and rules give the why, code gives the what; a contradiction between them is said, never smoothed over.
- Every line number is copied from a file read in this session. Unread means uncited.

## Order: what understanding needs, not file order

1. **Map:** the whole path in one arrow line (`Job → Service → Repository → table`); each step says where it sits.
2. **Data:** what the flow reads and writes, in its current state: the entity class for fields, the generated schema
   doc (or the migration that created it) only for a constraint the entity cannot show (unique index, check).
3. **Trigger:** who starts the flow and when.
4. **Flow:** execution order, outer to inner, one hop per step.
5. **Decisions:** each branch and its why, the design choice and the alternative it beats.
6. **Edges:** failure, concurrency, idempotency, the known weak spots.

## Step format

```
### 3/6 Loop over days · OrderSyncService.kt
How does one nightly run cover the whole month?
- `sync` takes the dates from `horizon.dates()` ([L41](src/.../OrderSyncService.kt:41))
- one transaction per day: `syncDay` per date, a failed day is logged and the rest go on ([L87-93](src/.../OrderSyncService.kt:87))
Why: a bad day must not roll back the other 30.
So: one day = one transaction.
```

- Header: `n/total`, concept name, ` · `, file name (`A.kt · B.kt` when two). Under it, the question the step answers.
- Bullet: the logic or method first, then its line or range as a clickable link `([L41](path:41))`, `([L87-93](path:87))`.
- `Why:` for a design decision, `Trap:` for a behaviour a reader would get wrong; at most one each per step.
- Close with one `So:` line: the mental model to keep. Domain words over code words; code names in backticks.
- A concrete example with values (`car 3, Saturday 14:00`) whenever a rule is abstract.

## Pace

- One step per message, 3-6 bullets. End with one prediction question about the next step ("a car both exams want at
  14:00: who gets it?") and wait.
- A wrong or unsure answer: re-explain that step from another angle with a concrete example before moving on.
- Last step: the whole chain in one line and the 2-3 invariants to remember.

## Never

- Reading code aloud line by line: say what the block achieves.
- A line number from memory, or from before an edit.
- A migration as the current schema when an entity or a generated schema doc exists.
- Two new concepts in one step.

Sources: Brooks (1983) top-down hypotheses; von Mayrhauser & Vans (1995) integrated comprehension model;
Soloway & Ehrlich (1984) beacons.
