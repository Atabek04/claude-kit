---
name: test-design
description: "Decides what to test, at which level and with how many cases before any test is written, and prunes a suite that grew slow or redundant: one behaviour a caller relies on per test, no second test of the same behaviour, the lowest level that can fail, equivalence classes and boundaries instead of every row, no new Spring/app context per class. Use for \"/kit:test-design\", \"write tests for X\", \"which tests do we need\", \"review the tests\", \"tests are slow\", \"too many tests\", \"prune the test suite\", and before kit:tdd lists its cases or kit:review judges a Tests axis."
argument-hint: "<behaviour, class or test package>"
---

# Test design

A test earns its place when it fails on a defect a caller would see and on nothing else. Agents write the opposite by
default: one test per sentence of the request, a second class that re-proves the first, a new app context for one
property. `rules/testing.md` names the shapes that protect nothing; this skill decides which tests exist at all.

## Before writing a test

1. **Name the behaviour** in one line: what a caller (user, API client, another service, a scheduled job) observes.
   No caller-visible behaviour, no test: getters, wiring, config defaults and framework features are not behaviour.
2. **Find the existing test.** Grep the suite for the endpoint, method, error code or literal the behaviour produces.
   Covered → stop, or add the missing case to that class. Never a second class for one feature. A new test that is
   green before the code changes repeats an old one or proves nothing: delete it.
3. **Pick the lowest level that can fail on it:** pure function or domain object → unit; one adapter, query or
   serializer → slice or a single-boundary integration test; a flow across the transaction, security and HTTP →
   full-context integration. A case a lower test already pins is not repeated higher up. Roughly 80% unit, 15%
   integration, 5% end-to-end: where integration tests outnumber unit tests, a new one states why a unit test cannot
   fail on it.
4. **List the cases:** one per equivalence class and both sides of each boundary (`<` vs `<=`, empty, maximum,
   maximum + 1), plus each failure the caller can see. A lookup or mapping table gets one case per distinct branch,
   never one per row.
5. **Keep the shared context:** an integration test extends the project's base class and adds no class-level property
   override, bean override or profile (each one starts another application context, even the same mock under another
   field name). A mock or a container more than one class needs lives in the base class or one shared annotation.
6. **Pick the cheapest real trigger:** an injected clock, a lowered retry delay or a direct call to the job, never a
   sleep or a long `await` window for something that must not happen.
7. **Pick when it runs, by priority.** Before the push: fast, reliable tests of what a user or the money depends on.
   After the push, in CI: the rest, under the project's existing slow tag. No third tier; a test no run includes is
   deleted.

## Done

- Each test names one behaviour and fails when its production line is broken (break it, watch red, restore).
- `grep` shows no other test asserting the same outcome at the same or a lower level.
- The suite's context count and runtime did not grow without a reason stated in the commit or MR.

## Pruning a suite

Rank by cost (log time per class, context starts, container starts), then for each class: delete tests whose
behaviour a lower or sibling test already pins; fold a duplicate class into the one that reads better, keeping only
its unique cases; move per-class mocks and property overrides into the base class; delete tests of shapes in
`rules/testing.md`. A test that is the only one pinning a behaviour stays, however slow: speed it up instead. Report
tests and seconds removed, and every behaviour that lost a test, with the grep that proves another one covers it.
