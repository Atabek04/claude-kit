---
name: sequence-diagram
description: "Draws or revises a sequence diagram of one runtime flow between people, apps, services and external systems, true to the code: reuses an existing diagram first, picks the level by the reader, shows real endpoints, statuses and error codes, states rules in guards, keeps tickets and change marks out of tracked files. Use for \"/kit:sequence-diagram\", \"draw a sequence diagram\", \"diagram this flow\", \"show how the services talk in X\", \"target flow for this ticket\", or when a spec or explanation needs one. Not for a business process with lanes and gateways (BPMN), a static architecture or class view, or a code walkthrough (kit:walkthrough)."
argument-hint: "<flow> [as-is|target]"
---

# Sequence diagram

One business process, one level, every arrow true to the code. The tool, render command and house style come from
the device or project rules (§ Diagrams); this skill owns what goes inside.

## Before drawing

- Search the repo for a diagram of the flow (`@startuml`, `sequenceDiagram`, `*.puml`, `*.mmd` under `docs/`). One
  exists → extend it, or copy it into a target version beside it, keeping its language, skin, section and failure
  style. Never draw a parallel one from scratch.
- A diagram made for a spec lives in the project's diagram folder and the spec links it: specs are deleted on landing.
- Name the one business process the diagram answers ("pay for a booking"). A request that spans two (paying and
  printing the act) gets two diagrams; say so in one line.
- Name the reader: an analyst gets domain words in the reader's language, a developer gets endpoints and payloads.
  The level follows from that reader's question, never from what the code happens to contain.
- Trace the flow in code first: the entry point of each participant, every outbound call, every branch that returns
  a different status. Pin the commit.

## Participants

- A lifeline is something that deploys or acts: a person, an app, a service, an external system, a broker. A class,
  a repository or a service's own database is a self-call on its owner (`EB -> EB : booking HELD → CONFIRMED`).
- A database gets a lifeline only when several services read or write it, or the storage itself is what the reader
  must see.
- Order lifelines left to right by first call, the initiator leftmost. `box` groups them only when ownership matters
  to the reader.

## Messages

- A call is its real method and path (`POST /api/v1/bookings`) or topic name; a payload lists only the fields this
  flow depends on, with example values (`txn_id=A`).
- A reply that changes the caller's next step carries the real status and code (`422 PAYMENT_REQUIRED`), never a
  paraphrase ("payment required", "error"). A reply that tells the reader nothing is left out.
- Async (broker, callback, fire-and-forget) uses the async arrow: the producer does not wait.
- A value the reader follows across steps (a payment id, a booking id) keeps one example value throughout. Inputs
  that only feed a condition stay generic (`{TRIAL_PRACTICE, window}`, not `11:00`).

## Branches and notes

- `alt` with a guard on each region, stated as the rule in domain words, true for every input ("the ИИН already has
  an active trial in this window"), never one example ("already booked at 11:00"); `opt` for a step that may not
  happen; `loop` names its bound.
- Two paths that both run and race (an event and the app's own call) are `par`, never `alt` "main/fallback"; which
  path the client takes comes from the consumer's doc or code.
- Failures are shown, at the step that fails or in one failures section, each with the outcome the caller sees.
- A note states an invariant or trap the arrows cannot show (an idempotency key, "the payment does not know the
  booking"); never narration of the next arrow.
- A protocol step whose purpose the reader cannot infer gets one note in the caller's voice: a two-phase payment's
  check is «can this key be paid, and how much?», its pay «money taken, record it».

## Delta

- A diagram in tracked docs shows the state the code has once its branch merges: no ticket key, no date, no
  decision log, no "new" or bold marks, no unverified claim. Git shows the change.
- Delta marks (bold, a legend note) belong only to a diagram shown in chat to explain a change, never to the file.

## Size

- About 40 arrows at most; above that, split by phase and name the split in each title.
- Cut a step the reader would not miss; keep every branch the change touches.

## Verify before sending

- Every arrow maps to code at `file:line` read this session, or a note marks it as assumed. A contradiction with an
  existing diagram or doc is said, never smoothed.
- Render it, open the image, check that no label overflows or overlaps. Break long labels by hand at a field
  boundary: the renderer splits tokens (`txn_id=70` / `01`).
- Check: one process, one level, no owned database as a lifeline, real codes on replies, rules not examples in
  guards, failures shown, no ticket or delta marks in a tracked file, existing diagram reused.

Sources: Ambler, "UML 2 Sequence Diagrams" (agilemodeling.com/artifacts/sequenceDiagram.htm); Brown, C4 model
dynamic diagram (c4model.com/diagrams/dynamic).
