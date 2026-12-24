# Judgment

Load before producing any finding, in a review and in the autonomous loop. It owns how a screen should look and what
earns a place in a report.

## A. Look, then filter

1. **Shoot one viewport at a time** (a full-page image reaches the model shrunk), at phone and desktop width, in every
   state, and open each image at full size.
2. **Describe each region before judging it:** text sizes, icon stroke and fill, edges, gaps, what is empty.
3. **Crop and enlarge** every input, caret, divider, icon row, mark beside text and card edge.
4. **Compare the states of one screen:** size and place of every shared container, control and label.
5. **Run each line of § B over each screen** and list every suspicion, with or without a rule, before dropping any.
6. **Confirm by measuring** (`scripts/look-audit.js`, `scripts/spacing-audit.js`, `getBoundingClientRect()`), then filter
   per § C. With only an image, estimate in px and say so.

## B. The screen

**Proportion and space**
- **Type scale:** neighbours of different rank differ by at least 1.2× in size and at most about 3×; text people read is
  at least 14px, meta 12px.
- **Focal point:** rank what the user came for, then check that size and weight follow the rank: the answer or question
  is the largest, and supporting facts, tags and controls draw less attention than it.
- **Width fits content:** a field is as wide as its longest value, prose is 45 to 75 characters, a card or row does not
  stretch to fill the viewport.
- **Empty space:** no row, card or screen is mostly blank while its content sits small in a corner; on desktop the spare
  width becomes a second column or a larger subject.
- **Grouping:** the gap around a group is larger than the gap inside it.
- **Alignment:** elements share an edge, baseline or centre; an action is as wide as the column it belongs to.

**Detail**
- **Clearance:** caret, underline, marks and diacritics touch no rule, border or neighbour; nothing covers a label. A
  still often misses the caret: type a word and measure.
- **Icons:** name each icon's fill, stroke, size and container in a row or list; the odd one out is a fault, and so is one
  whose meaning needs a tooltip.
- **One unit reads as one:** parts of a word, number or date share size, colour and baseline, and no box cuts through it.
- **One signal per state:** one mark, with its tint; a second mark for the same fact goes (a radio dot or a check inside a
  bordered choice, an outline around an underline).
- **Lines and frames** separate something, or go.

**State**
- **A container keeps its size and place** when its content changes: reveal, error, hint, loading.
- **A control shows its current value**, not the one a tap would give; progress and counters match the screen.
- **Nothing empty is announced:** no heading, label or row without content under it.
- **Every state is designed:** loading, empty, error, overflow, disabled; a whole-page failure fills the page.

**Meaning**
- **One primary action**, and the ways to what the user came for are visible without hunting.
- **One language per screen;** no raw code, key or internal name; every label says what happens.
- **One concept, one treatment** across screens; colour roles as the design system defines them, WCAG AA.
- **It explains itself:** a newcomer can say what each mark, tag and number is for.

## C. What reaches the report

| Bin | Test | Goes to |
|---|---|---|
| **DEFECT** | breaks § B or a project rule, or the page is visibly or functionally worse because of it | the report, with a decided fix |
| **PREFERENCE** | no line is broken and a user would not notice | dropped |
| **DEBT** | real, but on a screen out of scope or needing a product decision | one line under "Debt (not tasks)" |

- **Name the line it breaks** and the measured value. A fault a person would point at with no line for it is still a
  DEFECT: report it as `unlisted`, so the list can grow.
- **Verify intent:** a choice the design docs made is no defect, unless it breaks § B; then report both.
- **Neither "it hardly matters" nor the cost of the fix drops a finding.** The fix is the smallest change that removes it.
- **Severity:** P0 blocks use (broken function, WCAG A failure, wrong data shown); P1 a user sees at once or trips over;
  P2 the rest. P1 first, one line per fault across all its screens.

End every review with the bin tally (`N defects · M dropped · K debt`) and § B's four groups, each ✓ or ✗ with a note.

## D. Learning

A miss the owner points out becomes one row in the project's lesson file; a row seen twice becomes a rule. Edit or
replace an existing line before adding one, strike the row, and remove a line that never fires. A lesson true for any UI
goes to § B.
