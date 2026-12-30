---
paths:
  - "**/*.java"
  - "**/*.kt"
  - "**/*.kts"
  - "**/*.py"
  - "**/*.go"
  - "**/*.ts"
  - "**/*.tsx"
  - "**/*.js"
  - "**/*.jsx"
  - "**/*.sql"
  - "**/*.sh"
  - "**/*.yml"
  - "**/*.yaml"
  - "**/*.properties"
---

# Comments and naming

**The code says what, the name says it first, a comment says only why.**

## Comments

- **No comment is the default.** Try in order: a better name, a type, a function named after the "what", a test that
  proves the claim. History and rejected options go to the commit message or the decision log.
- **Keep one only if deleting it makes a competent reader wrong:** a non-obvious why, a contract the signature cannot
  carry (null meaning, bound, unit, encoding, ordering, idempotency, privacy), a trap, an upstream bug or standard with
  its link. The same test holds for KDoc, SQL `--`, `COMMENT ON`, config and test docs; an API description states the
  rule the consumer sees, never our internals.
- **Never restate** code, a name, a guard, `VALUES`, a class's fields or methods, another declaration's doc (link it) or
  how a caller uses a callee. No step narration, banners, section labels, praise, hedging or commented-out code.
- **A comment in a hunk you edit is yours:** check it against the code, then keep, fix or delete it. A wrong comment
  misleads the next reader more than none.
- **A fact lives once, at its owner:** a default or a trap on the line that decides it, a tuned value's why beside the
  value in config. That why comes from the measured p99 and max, or says there is no data.
- **True for a reader who never sees the diff:** no changelog, old value, incident, roadmap, unverified guess, or spec,
  ticket and batch ID. A timeless warning ("deliberately not X, because Y") stays. The only TODO is
  `TODO(<backlog file>#<item>): <what>`.
- **A condition's comment names the exact predicate** in domain words, with one possible reading.
- **Write a telegram:** `<fact the code cannot show>: <effect>`. ✗ `Partner systems without a staff JWT: the registry
  searches bookings by any ID, the panel writes the login log.` ✓ `Service accounts only: the response holds any
  citizen's bookings.`
- One line is the target, two for a tricky method, three for a large public API; `no-slop.sh` blocks a fourth and
  the 120-character width.

## Naming

- A method name is a verb phrase carrying its object (`findActiveBookings`), never a bare `get()`/`find()`/`run()`.
- No `data`/`result`/`item`/`temp` as a whole name, no `*Manager`/`*Helper`/`*Util`/`*Wrapper`/`*Container`/`*Processor`,
  no `utils`/`helpers` files, no `handle()`/`process()`, no `XServiceImpl` for a single impl, no boolean parameters, no
  `getX()` that does I/O or mutates (`fetchX`, `loadX`). Same concept, same word.
- One mold per kind of name (moment, boolean, bound), listed in the project's `CLAUDE.md`; reuse, never invent.
