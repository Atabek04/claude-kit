---
name: sequence-diagram
description: "Draws or revises a sequence diagram of one runtime flow between people, apps, services and external systems, true to the code: reuses an existing diagram first, picks the level by the reader, shows real endpoints, statuses and error codes, marks what a change adds. Use for \"/kit:sequence-diagram\", \"draw a sequence diagram\", \"diagram this flow\", \"show how the services talk in X\", \"target flow for this ticket\", or when a spec or explanation needs one. Not for a business process with lanes and gateways (BPMN), a static architecture or class view, or a code walkthrough (kit:walkthrough)."
argument-hint: "<flow> [as-is|target]"
---

# Sequence diagram

One business process, one level, every arrow true to the code. The tool, render command and house style come from
the device or project rules (§ Diagrams); this skill owns what goes inside.

## Before drawing

- Search the repo for a diagram of the flow (`@startuml`, `sequenceDiagram`, `*.puml`, `*.mmd` under `docs/`). One
  exists → extend it, or copy it into a target version beside it, keeping its language, skin, section and failure
  style. Never draw a parallel one from scratch.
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
- A value the reader follows across steps (a payment id, a booking id) keeps one example value throughout.

## Branches and notes

- `alt` with a guard on each region, stated in domain words; `opt` for a step that may not happen; `loop` names its
  bound.
- Failures are shown, at the step that fails or in one failures section, each with the outcome the caller sees.
- A note states an invariant or trap the arrows cannot show (an idempotency key, "the payment does not know the
  booking"); never narration of the next arrow.

## Delta

- The title states the version: "as is" or "target", with the ticket key where the project uses them.
- A target diagram marks what the change adds in one style (bold), says so in the caption or a legend note, and keeps
  unchanged steps plain so the change reads in context.

## Size

- About 40 arrows at most; above that, split by phase and name the split in each title.
- Cut a step the reader would not miss; keep every branch the change touches.

## Verify before sending

- Every arrow maps to code at `file:line` read this session, or a note marks it as assumed. A contradiction with an
  existing diagram or doc is said, never smoothed.
- Render it, open the image, check that no label overflows or overlaps.
- Check: one process, one level, no owned database as a lifeline, real codes on replies, failures shown, delta
  marked, existing diagram reused.

Sources: Ambler, "UML 2 Sequence Diagrams" (agilemodeling.com/artifacts/sequenceDiagram.htm); Brown, C4 model
dynamic diagram (c4model.com/diagrams/dynamic).
