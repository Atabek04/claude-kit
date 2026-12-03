# Judgment and taste

Load before producing any finding, in a review and in the autonomous loop. It decides what earns a place in a report;
the lists at the end are mandatory output.

## Three laws

1. **A report carries defects only.** Preferences are dropped, debt is logged apart. Never pad a report with work that
   will not be done.
2. **Cite or drop.** Every finding names the rule it breaks (a token, a measured px, a WCAG criterion, a line of the
   project's design docs or `CLAUDE.md`) or a taste dimension below.
3. **Verify intent before asserting a violation.** Is that neutral colour the deliberate "full" state? Is the page
   deliberately full width? Open the code or the design docs first: a confident wrong finding is worse than silence.

## A. Three bins, every candidate

| Bin | Test | Goes to |
|---|---|---|
| **DEFECT** | breaks a cited rule, or the page is visibly or functionally worse because of it | the report, with a decided fix |
| **PREFERENCE** | you would do it differently, no rule is broken, the page is not worse | dropped, never written |
| **DEBT** | real, but out of scope, pre-existing, or needs a product decision | one line under "Debt (not tasks)" |

A token nitpick whose visible result is fine and passes contrast is a PREFERENCE.

## B. Worth it, every surviving DEFECT

- Impact (who is hit, how often) against severity (broken or cosmetic): keep high impact whatever the effort, drop low
  impact.
- Litmus: **would a senior ship this to users without fixing it?** Yes → it was a PREFERENCE.
- The smallest change that removes the defect; no refactor riding along.
- Effort never drops a real defect: the change is cheap, the user's time is not.

## C. Taste, measurable

Cite the dimension by name in the finding.
- **Hierarchy:** one focal point per view, at most three weight levels, the eye lands where the task starts. Tell:
  two things fighting to be first.
- **Type:** the project's type ramp, at most two families. Tell: near-equal sizes that look like a bug.
- **Spacing and rhythm:** gaps from the spacing scale, aligned to a grid. Tell: ragged alignment, uneven padding.
- **Density:** operational density on data pages; no sparse form stretched across a wide page. Tell: the page feels
  empty while the user scrolls for data.
- **Colour and status:** tokens only, the accent only on interaction, status colours as the design system defines
  them, WCAG AA. Tell: an alarm colour for a normal state, the accent on an inert badge.
- **State completeness:** loading, empty, error, overflow and disabled are all designed. Tell: a blank screen while
  fetching, a silent API error.
- **Consistency:** one concept, one treatment across pages; one fact on one surface (`rules/typescript.md` § UI
  behaviour). Tell: the same action styled two ways, a banner and a toast for one condition.
- **Copy:** clear labels in every locale, one voice, sentence case, no truncation, no raw keys or codes, no leftovers
  of another language. Tell: a button that does not say what it does, an empty state with no next step. The rubric
  misses this most; lean on the owner's read of the gallery.

Anchor taste to a named product ("denser, like Linear's issue list" beats "feels sparse"). No hedging: state the call
and the principle.

## Emitted at the end of every review

1. **Bin tally:** `N defects kept · M preferences dropped · K debt logged`.
2. **Taste checklist:** the eight dimensions, each ✓ or ✗, a one-line note on every ✗.
3. **Per finding:** its rule or taste dimension and a one-line worth-it verdict.

## Promotion guard

A one-off correction stays in the project's correction log, never becomes a rule. Promote only a transferable lesson
("empty states name the next action") or a class that recurs about three times, put it where it fires (a taste line
here, a checklist row, `report.css`), strike the one-off rows, and remove rules that never fire.
