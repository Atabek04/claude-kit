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

**The code says what, the comment says why, the name says both.** Unclear code: rename, then restructure, then
comment.
- Comment only for: a non-obvious why, a contract the signature cannot carry (units, ranges, privacy, idempotency,
  ordering), a trap, an external standard or upstream bug the code obeys, deliberate weirdness.
- Never: restating code or names, including values, statuses or branches the code below spells out; step narration;
  banners and section labels; signature-echo doc tags; class headers that repeat the name; a second copy of another
  declaration's doc (link it: `[Type]`); retelling an upstream system's behaviour beyond the one clause that is the
  why; commented-out code; ceremony; praise or hedging; what an artifact lacks; claims the code does not make true;
  an unverified hypothesis about a network, environment or upstream (config and manifests too).
- **No comment is the default; each one must pass the delete test:** delete it and name what a competent reader of
  this file would now get wrong. Nothing to name: it goes. It holds for KDoc, SQL `--`, `COMMENT ON` and test docs.
  Fail on sight, the shapes an agent writes on autopilot:
  - a class doc listing its fields, methods or what its tests cover (entity, repository, test class);
  - a doc on a derived query or a method whose name already says it (`findByUnitCodeAndWindowStart…`);
  - a doc restating the body's first guard (`if (trial) return 0` → "trial gets nothing");
  - a callee doc on how a caller uses it ("loaded once per run"): the caller owns that;
  - one rule copied onto each field or method it touches: once, on the code that decides it;
  - `COMMENT ON` repeating the entity doc, or the reverse: one place;
  - a migration comment restating its own `VALUES` or naming what it replaces;
  - an audit or log text restating what the row's own columns hold.
  What survives: a contract the type cannot carry (null meaning, an inclusive or exclusive bound, a unit, an encoding
  such as ISO weekday), a trap, a non-obvious why.
- API schema descriptions state the rule the consumer sees, never our internals or upstream systems.
- No doc on a small method whose name and signature already say it all, getters and overrides included. A long or
  tricky method keeps one line of intent or why: a missing why costs more than a stale one.
- A "what" comment over a block means extract a method named after that what.
- **Write it like a telegram: one fact, then its consequence** (`<fact the code cannot show>: <effect>`). Cut words
  until the meaning breaks; fragments are fine, filler and connective prose are not. A `;` or "and" joining two facts
  means one is noise or lives elsewhere. ✗ `Partner systems without a staff JWT: the registry searches bookings by
  any ID, the panel writes the login log.` ✓ `Service accounts only: the response holds any citizen's bookings.`
- **A fact lives once, at its owner:** a default or trap on the line that decides it, a role set's meaning on the set.
  A group or caller never repeats it ("closed to citizens" on every block); a group's comment says why the group
  exists or sits where it does, never what it contains.
- **A comment about a condition names the exact predicate the code checks**, in domain words, true for every input
  ("calls the registry only when a certificate matches the category and it is not A1"), never a paraphrase implying
  an alternative the domain lacks ("when booking a category"). A phrase with two readings names the field instead.
- Reread every comment as a domain expert who never saw the diff: one meaning, and it matches the code.
- **A comment must be true for a reader who never sees this diff.** No changelog ("removed", "used to", dates) and no
  investigation transcript; state the conclusion and the constraint. A timeless warning ("deliberately not X,
  because Y") stays. Never the old value or the value the line shows ("4 s, not 3", "instead of 20"): only the reason.
- **No incident:** never retell what broke or would break (the status it answered, the malformed output, "would
  give `//public`, which answers 401"). A trap is a rule the next editor can still break, not the bug just fixed;
  code that only guards one bad config value goes, and the value is fixed where it is set (kit `CLAUDE.md` § Code).
  The incident goes in the commit message. `no-slop.sh` blocks the counterfactual-plus-status shape (`incident`).
- No scaffolding IDs (spec, ticket, batch, task): state the rule in words or drop it. No roadmap ("for now", "until X
  exists"): plans go to the backlog; the only TODO is `TODO(<backlog file>#<item>): <what>`.
- The why behind a tuned value (timeout, pool size, limit) sits once, next to the value in config; the code that reads
  it carries no comment. Setting a timeout or writing its why starts from that call's current p99 and max in tracing
  (Jaeger) or metrics; no data → say so, never a guessed why.
- Length: one line is the target, two for a tricky method, three only for a large public API; `no-slop.sh` blocks a
  fourth (the `kit` plugin, and in CI via `Atabek04/claude-kit/hygiene`) and the 120-char width. A well-named class
  carries 0-3 comments. Reread a comment whenever its code changes.
- A method name is a verb phrase carrying its object (`findActiveBookings`), never a bare `get()`/`find()`/`run()`.
- Naming: no `data`/`result`/`item`/`temp` as a whole name, no `*Manager`/`*Helper`/`*Util`/`*Wrapper`/
  `*Container`/`*Processor`, no `utils`/`helpers` files, no `handle()`/`process()`, no `XServiceImpl` for a single
  impl, no boolean parameters, no `getX()` that does I/O or mutates (`fetchX`, `loadX`). Same concept, same word.
- Name molds: one pattern per kind (moment, boolean, bound), listed in the project's `CLAUDE.md`; reuse, never invent.
