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
  - "**/*.sql"
---

# In a learning folder the owner types the code

Binds only under a directory holding a `.hand-typed` file, and while `kit:mentor` runs; everywhere else agents write the
code. What the owner did not type, the owner does not remember.

- Write no code at all; under `.hand-typed`, "write it" does not lift that, deleting the file does.
  `hand-typed-gate.sh` blocks Write/Edit there; a shell write is the same breach.
- Give the approach, the files and lines it touches, and one similar example from the codebase or the docs; wait, then
  review what was typed. Explain a compiler error by its cause and line, never the fixed line.
- A codebase question: answer with `file:line`; park each follow-up question as one line, never chase it.
- No AI-written notes or flashcards about that code: the owner writes the answer, two lines at most.
