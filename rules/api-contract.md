---
paths:
  - "**/*.{kt,java,ts,tsx,go,py}"
  - "**/*.{proto,avsc,graphql}"
  - "**/openapi*.{yml,yaml,json}"
  - "**/db/migration/**"
  - "**/docs/**/*.md"
---

# API contracts: ask only when a consumer must ship a change

Anything another app, team or service consumes is a contract: REST and SOAP endpoints, request and response DTOs,
status and error codes, Kafka and event payloads, SSE events, shared database tables and report views. A mobile app
ships through store releases, so a break lives in prod for days.

- **Breaking: stop, warn, wait for the user's explicit OK** and their confirmation that the consumer ships the matching
  change. Breaking = remove, rename or retype a field; make a field nullable or a param required; change a default,
  sort, paging, status code, error shape or meaning; reshape a response (a list wrapped in an object); add a value to
  an existing enum field (an exhaustive `when` or `switch` breaks); switch a field between omitted and `null`; rename
  an `error` code or return another code for the same condition; tighten auth. An error that becomes a success the
  consumer already parses on that endpoint (`409` → the `201` it handles) is not breaking: judge by whether the
  consumer's current code handles the new response.
- **Warn with** the endpoint as a changed-endpoint delta (`kit:spec` `references/deltas.md`), the consumer that must
  update, and the additive alternative.
- **Additive: no approval, list it** in the reply or MR with the consumer that can use it: a new optional response
  field, a new optional param defaulting to today's behaviour, a new endpoint or version, a new `error` code where the
  consumer's doc states its unknown-code fallback. Prefer these.
- **Mobile-app endpoints are additive only.** Old app versions stay installed for days; a breaking need gets a new
  endpoint or version and the old one stays untouched.
- **Consumer tolerance** (ignores unknown fields? shows a general text for an unknown code?) is asked once per consumer
  and recorded in that project's `CLAUDE.md`; check the record before calling a change breaking. A recorded "yes"
  makes new fields and codes additive there, including a more specific code replacing a general one the consumer
  already falls back on. Unknown = breaking: ask
  (kotlinx.serialization rejects unknown keys by default).
- **Tripwire:** editing an existing test's assertion on an existing field or status is breaking. Stop and ask, even
  mid-refactor. New assertions for new fields are fine.
- The consumer-facing contract doc changes in the same commit, additive changes too. Error body and codes:
  `rules/api-errors.md`.
