---
paths:
  - "**/*.kt"
  - "**/*.kts"
  - "**/*.java"
  - "**/pom.xml"
---

# Kotlin and Java

- KDoc/Javadoc only on public API that has a contract to state; private code gets a name, not a doc. A one-line doc
  stays on one line. A doc that is hard to write, or must explain internals, signals a bad name or design: fix that.
- No `@param` / `@return` tags; fold the meaning into the sentence (Kotlin coding conventions).
- Acronyms: two letters stay upper (`IOStream`), three or more capitalise only the first (`HttpClient`).
- Absent values are Kotlin nullable `T?`, never `Optional<T>`.
- Booleans read as assertions (`isDue`, `hasRoot`), never negated; collections are plural nouns.
- A JVM-wide singleton (`object`, static field) that loads resources names its own class's loader, never the thread
  context loader: that is a per-context web loader, dead once its context closes (test context cache, devtools).
- A generated type (JAXB, OpenAPI, Avro) sharing a simple name with ours: rename ours with a role suffix
  (`EncumbranceEntity`), never fully qualify in code; only JPQL `select new` keeps the full name.
- REST handlers are `<verb><Resource>` (`createBooking`, `listBookings`); properties are nouns. No type in a name
  (`bookingList` → `bookings`), no class name in a member (`Booking.status`), no invented abbreviation (`req`, `cnt`).
- No wildcard imports. Static imports only for test assertions, mock builders and `Math`/`Collections`.

## Kotlin idioms

Write Kotlin, not Java in Kotlin syntax:
- reified generics over `::class.java` (`readValue<T>(json)`, `bodyToMono<T>()`); no redundant SAM constructors;
- no `!!` unless the invariant is proven beside it: `?.`, `?:`, `requireNotNull` or `checkNotNull` with a message;
- expression bodies for one-liners, `when` over if-else ladders, `sealed` or `enum` for a closed set;
- collection operations over manual loops; default and named arguments over overloads and builders;
- DTOs are `data class` changed through `copy()`; `val` over `var`; `List`, never `MutableList`, in a public
  signature; string templates over `StringBuilder` for a simple join;
- a blank line between annotated primary-constructor fields, so stacked annotations never merge with the next field.

## Spring and Maven

- A controller returns the DTO, with `@ResponseStatus` for a non-200 code; `ResponseEntity` only for a streaming
  response (SSE) that must set headers. A controller method is one line delegating to a service: validation, logic
  and logging live in the service.
- Constructor injection only: the Kotlin primary constructor, Lombok `@RequiredArgsConstructor` in Java. Java never
  hand-writes a constructor, accessor or logger field that Lombok generates.
- One `@RestControllerAdvice` maps every exception to the error body (`rules/api-errors.md`), the security entry
  point's 401 and 403 included. Log once, before the throw, never again in the handler.
- No external call (HTTP, SOAP, a broker publish that waits) inside a `@Transactional` block: read in one transaction,
  close it, call, write the result in a new one. A held transaction pins a pool connection for the call's latency.
- Logs carry ids, statuses and counts: never a password, token, personal data (national id, phone, name, document
  number), a SOAP body or a whole DTO. A correlation id goes in MDC.
- Every dependency version sits in a pom `<properties>` entry, never inline.
