---
name: mr
description: "Opens a merge request or pull request on GitLab or GitHub and writes or rewrites its title and description so a reviewer with no context can review it: the problem, the schema and API deltas, what to check, how it was tested. Use for \"/kit:mr\", \"open an MR\", \"create a PR\", \"write the MR description\", \"rewrite the description\", \"push and open a review\", or whenever a skill or project rule asks for an MR or PR body. Release steps of one company (prod tags, messages to ops) stay in the device or project skill."
argument-hint: "<MR or PR number, or the branch>"
---

# Merge requests and pull requests

The diff shows what changed. The description carries the why, the contract change, what to check and where to look.
It stays in history, so it must make sense in a year (Google eng-practices, "CL descriptions"). Every line earns its
place; never a recap of the diff.

Read the diff and the commit log first (`git log --format=%B base..HEAD`, `git diff --stat base...HEAD`); write
nothing from memory of the session. Write in the language of the repo's MR history.

## Title

Imperative, specific, stands alone in `git log`: "Return stable error codes for payment failures", never "Fix bug"
or "Updates".

## Opening

No header. The problem in one to three sentences (who hits it, what fails today), then the solution in one or two.
Then the ticket links, only if the repo's MR history carries them. A reader who stops here knows why the MR exists.
Work that already has a ticket or MR (another team's part, a follow-up) is linked where it is named, never retold.

## Contract sections, when the MR changes one

In this order, each only when true, named plainly in the MR's language ("Schema", "API", "Events"). The blocks are
shaped by `kit:spec` [references/deltas.md](../spec/references/deltas.md): deltas only, `sql` lines, `jsonc` blocks with
`// new`, `// was:`, `// removed`, and a line above each block saying additive or breaking and naming the consumer.
What an MR adds on top of the spec's blocks:
- **Schema:** the migration file; what existing rows get; a data migration's rule, whether it is idempotent, and the
  row counts it touches on prod, dated.
- **API:** an endpoint this MR only calls is one bullet with the fields it now reads or sends and a link to the
  producer's MR, never a second block. Each contract is drawn once, in the MR of the service that owns it.
- **Config:** each new, renamed or removed env var or secret: its name, required or its default, what it holds
  (never a value), the stages that need it. Who sets it goes to `## Rollout`.
- Example values are test data, never a real person's or customer's.

## Behaviour sections

- Group what a reviewer must check into 1-4 themes; each gets a `##` header that says what the theme is ("Receipt on
  the booking", "Failures that used to be 500"). Never a generic `## Summary`, `## Changes` or `## Code`.
- Under a header: bullets, effect first. Name a symbol only where the reviewer must open it: transaction
  boundaries, failure and fallback paths, the one place that writes a value, what looks wrong but is deliberate.
  A sub-bullet only for a rule, edge case or value the reviewer needs. Two levels at most.
- Describe the shape of the change, not an inventory; group the long tail in one line ("docs updated").

## Optional sections, each only when true

- `## Decisions`: a trade-off made during the work that the spec or ticket does not hold, the runner-up, the known
  shortcomings.
- `## Not in this MR`: deliberate scope cuts and follow-ups.
- `## Rollout`: every step outside the diff that shipping needs, in order: deploy order across repos, flags, and
  actions owned by others (DevOps: env vars, secrets, routes; frontend or mobile: the matching change; the BA: a
  check on a stage). One bullet each: the owner, the action, what it blocks (merge, test, prod or nothing), and
  the ticket or MR linked when one exists. A wrong order says what it breaks; a stage the change must not reach
  before a consumer ships says so.

## Test plan

Checkboxes of what was actually run (build, tests, a migration on a real database, a call on a test environment),
with the commit or pipeline it ran on. Unrun stays unticked. Never "tests added" or test counts.

## Size

A small MR (one theme, no contract change) is the title, the opening and a test plan, with no headers. More than
four behaviour sections, or a theme the reviewer cannot hold in one sentence, means the MR is too big: split it
(refactor apart from behaviour change, contract apart from cleanup) or say in the opening why it cannot be. Contract
sections do not count toward the limit.

## Rules

- A link is extra, never the only carrier of the reason.
- No AI attribution, no praise, no "this MR".
- Re-read before the last push: review often changes what the MR does.

## Opening and editing it

Write the body to a file with the Write tool, then run the helper. It picks GitLab or GitHub from `origin`
(`github.com` is GitHub, any other host GitLab) and never prints a token:

```bash
"${CLAUDE_PLUGIN_ROOT}/scripts/mr.sh" open <source> <target> "<title>" <body-file>   # prints "exists N URL" or "created N URL"
"${CLAUDE_PLUGIN_ROOT}/scripts/mr.sh" describe <number> <body-file> ["<title>"]     # replaces the description
"${CLAUDE_PLUGIN_ROOT}/scripts/mr.sh" status <number>                               # "N state target merge-status pipeline"
"${CLAUDE_PLUGIN_ROOT}/scripts/mr.sh" retarget <number> <branch>                    # a stacked request after its base merged
"${CLAUDE_PLUGIN_ROOT}/scripts/mr.sh" merge <number>                                # only when mergeable; keeps the source branch
```

- `open` returns the open MR of the source branch when there is one, so it never makes a duplicate.
- `merge` is for the branch the project lets you merge (its `CLAUDE.md` names who merges which branch). For anything
  the helper lacks, call the API directly with `$GITLAB_TOKEN` in a `PRIVATE-TOKEN` header, never printing it.
- Authentication: call the helper straight away, no check first. GitLab reads `GITLAB_TOKEN`, GitHub the `gh` login.
  On "not set" or "refused", tell the user which variable or login to fix; never read, print or search for the
  token (no `~/.netrc`, no credential helper).
- The target branch follows the repo's branch model (`git branch -vv`, merge history); ask when it is unclear.

## Shape of a good one

````
Keep the payment receipt on the booking

Staff cannot match a booking to the receipt a citizen brings for a refund: the booking stores nothing about the
payment. A confirmed booking now keeps the receipt that paid for it and shows it in the admin list.

## Schema
`V12__booking_receipt.sql`, new columns; existing rows stay null and show a dash.
```sql
booking.payment_txn_id  VARCHAR(50)    null  -- the provider's transaction id
booking.paid_amount     NUMERIC(12,2)  null  -- price of one unit
```

## API
Additive, admin panel.
```jsonc
GET /api/v1/admin/bookings
200 OK
{
  ...
  "paymentTxnId": "5099991111",  // new, null without a receipt
  "paidAmount": 4500.00          // new
}
```
- Calls `POST /payments/consume` and reads its new `txnId`, `amount` (payments!30).

## Receipt on the booking
- Written once, in the transaction that confirms the booking; `Booking.storeReceipt` is the only writer
- A spent credit with no readable receipt still confirms; the receipt stays empty

## Config
- `PAYMENTS_CONSUME_TIMEOUT_MS`: optional, default 3000, timeout of `POST /payments/consume`; test and prod

## Rollout
- payments!30 first; any other order shows dashes until it lands
- Admin web: receipt column, admin-web!41; nothing blocks on it

## Test plan
- [x] MR pipeline green on `83b1704`
- [x] Migration on Postgres 18
- [ ] Receipt visible on the test stage
````
