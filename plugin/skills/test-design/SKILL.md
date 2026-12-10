---
name: test-design
description: "Prunes a test suite that grew slow or redundant: ranks classes by cost, then deletes, merges or speeds up each one without losing a guarded behaviour. Use for \"/kit:test-design\", \"tests are slow\", \"too many tests\", \"prune the test suite\", \"which tests can we delete\". Not for writing tests: rules/testing.md owns that."
argument-hint: "<test package or class>"
---

# Pruning a test suite

Redundant and slow are two defects: deleting duplicates saves upkeep, sharing contexts saves time. `rules/testing.md`
decides what a test must be; this skill applies it to the tests that already exist.

1. **Measure:** test count, wall time, time per class, context and container starts. Separate the suite's time from
   the runner's (queueing, downloads).
2. **Classify every class by its cost:** keep, trim, merge, delete, make faster. Show the table and wait for the OK.
   A deletion names the test that still fails for the same defect, found by grep.
3. **Apply in small commits,** each green on the classes it touched:
   - delete what another test pins at the same or a lower level, the shapes of `rules/testing.md`, and tests of
     one-off code already applied everywhere;
   - fold a duplicate class into its sibling, keeping only the unique cases;
   - move per-class mocks, containers and properties into a shared base class.
4. **Keep the only test of a behaviour, however slow:** speed it up instead.
5. **Finish with one clean full run** (stale compiled classes fail first). Report before and after, every behaviour
   that lost a test, and the tests that guard nothing.
