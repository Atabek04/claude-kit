---
paths:
  - "**/*.md"
---

# Written artifacts: complete, not padded

Specs, MRs, docs, tickets and their comments. Chat replies follow `CLAUDE.md` § Chat replies.

- Cut words, never facts: every caveat, question and edge case the reader needs stays. Lead with the decision; context
  after, only if it changes what the reader does. Bullets over prose for 2+ points; sentences of about 15-20 words,
  one idea each.
- No real personal data in anything that leaves the chat (MR, commit, ticket, doc, TODO, code, test): describe the
  case by date and place, and examples use test values only.

## Acceptance criteria

The only owner of this rule; specs, tickets and skills point here.
- One observable outcome per item, with concrete values (endpoint, status, field, code, number). Someone who did not
  write it can check it, and it can fail. What, never how.
- No boilerplate: no item that restates the title, no process item ("tests written", "docs updated", "agreed with X")
  unless that artifact is the deliverable, no padding to a count and no count cap.
- Failure, empty and boundary cases the feature needs are their own items, not clauses inside one.
- A rule checklist for backend, data and contract work; Given/When/Then only for a user flow with branches.
