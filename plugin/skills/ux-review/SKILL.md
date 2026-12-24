---
name: ux-review
description: Live UX and UI audit of a web page in a real browser through Playwright: screenshots per viewport and state, a checklist for proportion, space, state and meaning, a gate that keeps only real defects, a report, a fresh-session fix handoff and, on request, a before/after PDF for the owner. Use for "/kit:ux-review", "review this page", "audit the UI", "does this look right", "check the design", "visual audit", "check accessibility", "is this ready to ship" on a route, and after frontend work whose page has not been opened in a browser yet. Not for a code diff review (kit:review) or a new design (kit:frontend-design).
---

# UX review

Audit a page live in a browser, phase by phase. `references/judgment.md` owns how to look, what a good screen is and
which findings survive.

## 1. Arguments

`[page-path] [--scope=<scope>] [--write-backlog] [--fix] [--pdf]`

- **Page path:** the route. Omitted and nothing obvious in context: ask once.
- **Scope** (default `visual` + `ux-flow`):

| `--scope` | Sections |
|---|---|
| `visual` | hierarchy, contrast, tokens, spacing, density |
| `ux-flow` | navigation, affordances, loading, empty and error states, surface choice |
| `crud` | create, update and delete flows end to end with screenshots |
| `data` | tables and grids: density, status colours, no raw ids, live updates |
| `full` | all |

- `--write-backlog`: findings go to `TODO.md`. `--fix`: fix P0 and P1 here, then re-verify. `--pdf`: the owner's PDF.

## 2. Pre-flight

Read before any screenshot:
1. The project file, `.claude/ux-review.md` or `.claude/review/visual.md`: design docs to load, how to start the app and
   get past the login, roles, viewports, locales, its own checklist rows and lesson file. Missing: ask for the design
   rules once.
2. The design docs it names (tokens, status colours, component rules) and `rules/typescript.md` § UI behaviour.
3. `references/judgment.md`.

## 3. Capture

- **Server:** `curl -s -o /dev/null -w '%{http_code}' <url>`; down → start it as the project file says.
- **Auth:** the project file's route past the login; never stop at the login page. With roles, review with one the
  page admits and confirm one it refuses lands on the refused screen.
- **Per viewport:** navigate → resize → screenshot, opened and looked at → snapshot → console messages (zero errors is
  the bar). Viewports from the project file, else 1440×900 and 390×844. A snapshot shows structure, never looks.
- **States**, whichever apply: initial, empty, loading, error (invalid form, backend down), filled, overflow (many
  rows, long names), every locale whose strings changed, a live update without a reload where the page has one.
- **Capture manifest** as you go: `(page, viewport, state, path)` per screenshot, saved as
  `docs/reviews/assets/<date>-<slug>-<viewport>-<state>.png`; the PDF gallery reuses it.

## 4. Checklist

Mark each ✓ or ✗ with a one-line note; the project file adds its own rows.

| # | Check | Tool |
|---|---|---|
| V1 | `references/judgment.md` § A and § B, per screen and state | screenshot, crops |
| V2 | Design tokens only, no raw hex or off-scale sizes | read source, evaluate |
| V3 | Surfaces separate from the background by tone and border, not shadow alone | screenshot |
| V4 | Surface fits the task: short form in a modal, medium task in a drawer, monitor on a page | screenshot |
| V5 | Spacing, measured: `scripts/spacing-audit.js` returns `[]` per state (below) | evaluate |
| V6 | Look, measured: `scripts/look-audit.js` returns `[]` per state (below) | evaluate |
| D1 | Dense legible tables; numbers right-aligned; no raw ids in labels or inputs | snapshot |
| E1 | An empty state names what is empty and the next step | screenshot |
| E2 | API errors shown with a mapped message, never swallowed | console, screenshot |
| E3 | Keyboard reachable, visible focus; icon-only buttons have `aria-label` | snapshot, evaluate |
| E4 | Copy complete in every locale, no truncation, no emoji | screenshot |

**V6, look.** Evaluate the script's source with the root to check before and after each state change:
- `caret`: under 3px between the caret and the rule under a text field.
- `wide`: a field over 640px whose value leaves more than 70% of it empty.
- `resize`: a card or panel that changed height since the previous call; a finding unless the user asked for it to open.

**V5, spacing.** Evaluate it the same way in every state that adds boxes: errors shown, the longest content, an extra
row. Each row it returns is a finding:
- `pad`: content off-centre in its box, left vs right or top vs bottom over 2px.
- `tight`: content under 6px from a side of its box.
- `pill`: a fully rounded box whose side padding is under half its height.
- `edge`: a box closer to its container's right edge than the container's content sits from its left.
- `height`: sibling controls (buttons, inputs, selects) with different heights.
Round badges and text highlights under 18px are skipped. A misfire of either script: narrow it and add the case to its
`.fixture.html` (`#allow` returns `[]`, each `#deny` case its one rule).

## 5. Findings

Every candidate goes through `references/judgment.md` § C. Only a DEFECT is written:

```
### [P0|P1|P2] <Short title>: <checklist id or § B line>

**Problem:** <the rule broken and the measured value>
**Options:** A. <option>: pro / con · B. <option>: pro / con
**Decision:** <A or B, one-sentence reason>
**Fix location:** `<file>:<line>`
```

## 6. Report, and the optional PDF

`docs/reviews/<YYYY-MM-DD>-ux-<page-slug>.md`: scope, viewports, states, roles; the checklist with its pass rate;
findings P0 → P1 → P2; **Debt (not tasks)**; screenshots; and the closing tally `references/judgment.md` § C asks for.

**`--pdf`** is the owner's artifact; the `.md` is for agents.
1. **Graduation gate:** re-challenge every finding (a real rule? intent verified? a preference smuggled in?) and log
   `graduation: kept X of Y`.
2. Write `docs/reviews/<date>-ux-<slug>.pdf.md` in the report dialect (the `build_report.py` docstring): a `::: cover`
   with `[VERDICT: ...]` and `[STATS: kept=N dropped=M debt=K]`; one `::: finding` card per finding with
   `[COMPARE: before | after | caption]` or `[SHOT: shot | caption]`; `::: warning` for debt; a `::: gallery` of the
   manifest, lines only appended, never reordered.
3. Render with `python3 <this skill's base directory>/scripts/build_report.py <file>.pdf.md` (needs `weasyprint`,
   `markdown`, `pygments`, `Pillow`; no `-I`, it hides user-installed packages), then send the PDF.

A before/after needs two points in time: the audit captures `__before`; the fix phase replays the same state and
captures `__after` only when the probe that found the defect now passes.

## 7. Backlog (`--write-backlog` or on confirmation)

Each finding becomes a checkbox in `TODO.md` under `### UX: <page>`, with `file:line` and the decided fix. De-duplicate
first.

## 8. Handoff, always

A fresh-session brief per `kit:brief`: role (senior frontend engineer, one finding at a time, verified in the browser
before the next), the stack and how to run it, the findings P0 → P1 → P2 each with its cause, decided fix and exact
verify steps, the verification gate (same probe, zero console errors, every viewport), the gotchas, and "read the
backend controller before assuming an API". Copy it to the clipboard (device rule for how), reply "Handoff copied"
plus 3-5 bullets. Fixing happens in that session or under `--fix`; no background agent writes the fixes.

## 9. Verification (`--fix`)

Per finding by severity: the smallest correct fix, the same probe again, the after shot only when it passes, re-check
only the items that failed, update the report. Done and delivered: offer, never auto-delete, to remove the review files.

## 10. Corrections

An owner correction ("you missed X", "not a real finding") follows `references/judgment.md` § D the same turn; a lesson
for the kit ends the report as a `Lesson:` line. A continuous version: `references/autonomous-loop.md`.
