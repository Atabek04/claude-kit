---
paths:
  - "**/*.ts"
  - "**/*.tsx"
  - "**/*.js"
  - "**/*.mjs"
---

# TypeScript

- JSDoc only when the type cannot carry the meaning (units, ranges, side effects, ownership); types are the docs.
- A file is named for its single export; a file with no dominant export gets split.
- React components are noun phrases for what the user sees (`DueCardsQueue`, not `CardsWrapper`); hooks are `useX`
  where X is what they return or grant.
- A shared UI control owns its width: segmented controls, toggles, chips and buttons size to their content in any
  parent; only text inputs, selects and textareas stretch to the field. A call site wrapping it to stop the stretch
  means the primitive is wrong: fix it there.

## React Compiler

When the project enables it, its `react-hooks/*` lint rules fail CI; write code that passes them from the start.
- `set-state-in-effect`: no synchronous `setState` in a `useEffect` body; derive the value, use
  `useSyncExternalStore`, or remount with `key` (a modal rendered as `{open && <Modal/>}` resets on close).
- `purity`: no `Date.now()` or `Math.random()` during render; time-dependent state lives in a keyed child.
- `preserve-manual-memoization`: no `useMemo` or `useCallback` without a measured reason; the compiler memoizes.
- `immutability`: a callback never reads a `const` declared later in the component.
- `incompatible-library`: React Hook Form `useWatch({ control, name })`, never `watch()`.
- No ternary used as a statement (`cond ? a() : b()` on its own line): `if`/`else`.

## UI behaviour

- One fact, one surface: a state is announced in one place, never a banner, a chip and a toast at once. A persistent
  condition (offline, outage) is a banner or chip bound to the state; a one-off outcome (saved) is a toast.
- A form maps to an API payload without `!` or `as` casts: validate, block submit and show the field error, so a
  null in a required field never goes out.
- A variant of an existing component is a prop, never a copy; two solutions for one job become one, never three.
- The main result is open on arrival: a single result is expanded, so is the first of several; collapse is for
  history and noise.
- A card states its status once: two chips that restate each other become one whose colour carries the second fact.
- A field keeps its label above it; a placeholder only says what the label cannot (which inputs a search accepts),
  and format rules go in the validation message.
- One copy key per concept, reused: two keys with near-identical text mean two surfaces that should be one.
- A storage distinction (own vs inherited value, override vs default, a row vs its absence) stays out of the UI: no
  badge, per-item revert or label for it, unless the person must decide with it. The UI shows the value in effect;
  editing back to the inherited value drops the override, and one reset in the editor undoes the edits.
- A reset button only for a filter bar of 3+ filters or a complex one (date range, multi-select, free text).
