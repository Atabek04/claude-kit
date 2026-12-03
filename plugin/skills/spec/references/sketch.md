# Sketch: a plan in chat

A sketch is a spec not yet written to a file: the same decisions, in one chat message. It needs no `project.md`.

Order, with an empty section left out:

- **Problem:** who is hurt now, with a number. **Rule:** the business rule in plain words.
- **Now:** and **After:**, one line each.
- Options and the pick, only where a real choice exists, per kit `CLAUDE.md` § Decisions.
- `### Changes`: one bullet per service or app, what changes, not how. No class names, steps or tests unless asked.
- `### Schema` and `### API`: [deltas.md](deltas.md).
- `### Open questions`: each names who answers.
- **Next:** `kit:spec create <name>` when the work spans more than one session or touches schema or API across
  modules; `kit:tdd` when one session finishes it.

- One message, never chunked: the sub-headers make it scannable. Bullets one line; code only in Schema and API.
- Every existing table, column, DTO field and endpoint is read from the open file before it is shown; anything else
  is new and carries the delta notation.
- `kit:spec-write` starts from a sketch in the conversation and does not re-ask what it settled.
