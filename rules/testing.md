---
paths:
  - "**/*.{test,spec}.{ts,tsx,js,jsx}"
  - "**/__tests__/**"
  - "**/src/test/**"
  - "**/src/*Test/**"
  - "**/tests/**"
  - "**/test_*.py"
  - "**/*_test.{py,go}"
---

# Tests

**Before writing a test, name the defect that would turn only this test red. No such defect, no test.**

## Principles

- **Behaviour, not criteria.** Test what a caller would notice breaking; requirements and methods are not a test
  count. A new default or wording is a decision, not a defect.
- **One home per behaviour.** Change its test before adding another, and delete the one it replaces. No second class
  per feature, no class per production class; a test born green goes.
- **Lowest level that can fail.** A unit test unless only the query, transaction, security or HTTP can go red; never
  both. Roughly 80% unit, 15% integration, 5% end-to-end.
- **A test brings data, never an environment.** Contexts, containers and mocks belong to the suite.
- **Never wait.** Control time; a sleep measures the machine.
- **Speed decides when it runs.** Before the push, what users or money depend on; the rest after it, under the
  project's slow tag. A test no run includes goes.
- **Green where CI runs it.** Before the MR, a new test passes under CI's exact test command with only what the runner
  has: on a runner without Docker, a container test must match the pattern that job excludes.
- **A test lives as long as its behaviour.** One-off code (a data migration) is verified once, then its test goes.
- **A second opinion finds defects, not coverage.** It leaves a test only for a defect it found.

## Shapes that protect nothing

A green suite is the target an agent optimises for. These shapes pass while protecting nothing or break someone
else's test; never write them, and name them when you find them. A project's own testing rules take precedence.

- **Unguarded:** delete or invert the production line the assertion is meant to guard and the test still passes, so
  it protects nothing. Check every new test this way by running it: delete or invert the line, see the test red,
  restore.
- **Tautological:** the expected value comes from the code under test (printed by running it, recomputed with its
  formula, read from its constants, returned by a mock the test configured). Take it from the spec, as a literal.
- **Structural:** the test asserts how the code is written (reads source text, pins private calls), so it breaks on a
  refactor and misses real bugs. Run the code and assert what it does.
- **Mock-the-world:** the unit under test or a type the project owns is mocked, or a boundary fake never fails. Fake
  only paid or slow boundaries, with their real wire format and failure modes; an outage or timeout fake is probed
  inside the test before its green counts.
- **Special-cased:** production code recognises a test's input. Solve for every valid input; a test that looks wrong
  is reported, never satisfied.
- **Leaky:** on a shared database, cache or app context, the test leaves rows or keys behind, or inserts a state no
  production writer can produce, and an unrelated test fails later in another order. Delete what you insert, build
  fixtures through the code's writers or with every field the invariant needs, and let the database enforce it.
- **Clock-bound:** a performance test asserts wall time inside a shared run, so it measures the machine's load. Assert
  a statement count or a query plan, or time it in isolation.
- **Duplicate:** a second test or class asserts an outcome another test already pins at the same or a lower level, so
  one defect fails twice and every change edits both.
- **Config pin:** the test asserts a default value, a config file's text, a description string or that a class or
  bean is absent, so it restates the code and fails only on a rename. Assert the behaviour the value drives.
- **Context-splitting:** a class adds its own property override, bean override or profile to a shared integration
  base, so the suite starts one more application context for it; the same mock under another field name counts. Put
  shared mocks and properties in the base class or one shared annotation.
- **Weak:** the test asserts only `isNotNull()`, a `2xx` or "no exception", or re-types one mapping-table row with no
  real trigger. It verifies no behaviour.
- **Framework:** the test proves the library works (JPA saves, Jackson maps a plain field, bcrypt hashes, Spring
  injects), not a rule of ours. Delete it, or assert the rule our code puts on top.
- **Slow:** a unit test over a second, or an integration test far above the suite's median, hides a sleep, a real
  network call or a fresh context. Find that cause and remove it; keep the behaviour pinned.

## How a test is built

- Cases: one per equivalence class and both sides of each boundary, plus each failure the caller can see. A mapping
  table gets one per distinct branch, never one per row.
- One behaviour a caller relies on, named after it; one reason to fail, so the failure message names what broke. A
  name that needs "and" is two tests. Arrange, act and assert are split by blank lines, never by comments. Objects
  several tests build come from one factory with overrides; the values the test is about stay visible in it.
- Contract values (error code, `details`, status, enum string, field name) are literals; a contract literal changes
  only with its consumer. Incidental values (message text, timestamps, generated ids, an order the API does not
  promise) are never asserted.
- Reach an error through its real trigger (a full window, a stubbed upstream answering 503), never by throwing it from
  a mock, and test every error an endpoint documents. Assert what leaves the system: response, row, audit entry,
  event. `verify` only an outbound effect that is itself the behaviour (a push sent, a charge made once).
- No logic in a test (loops, `if`, string building); a parameterized test lists its cases as literals. No sleep, wall
  clock or unseeded random: a test passes in any order and at any hour.
- Time: the test JVM runs in the production zone or pins it. A native query binds `Instant`, `LocalDateTime` and
  `LocalTime` through the JVM zone, so a developer JVM outside UTC writes shifted values that a read through the same
  binding hides. A test keyed to the calendar day uses times minutes from now, or skips near midnight.
