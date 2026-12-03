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

A green suite is the target an agent optimises for. These shapes pass while protecting nothing or break someone
else's test; never write them, and name them when you find them. A project's own testing rules take precedence.

- **Unguarded:** delete or invert the production line the assertion is meant to guard and the test still passes, so
  it protects nothing. Check every new test this way by reading the code.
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
  one defect fails twice and every change edits both. Grep first and extend the existing test (`kit:test-design`).
- **Config pin:** the test asserts a default value, a config file's text, a description string or that a class or
  bean is absent, so it restates the code and fails only on a rename. Assert the behaviour the value drives.
- **Context-splitting:** a class adds its own property override, bean override or profile to a shared integration
  base, so the suite starts one more application context for it. Put shared mocks and properties in the base class.
