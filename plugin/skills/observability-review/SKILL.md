---
name: observability-review
description: Reviews a service's metrics and observability instrumentation (Prometheus, Micrometer, OpenTelemetry) against RED, USE, business signals and SLOs, and for microservices which service should own each metric. Produces a gap list with the exact metric and labels to add, plus cardinality, SLO and duplication fixes. Use for "/kit:observability-review", "review my metrics", "are these the right metrics", "observability review", or when designing or auditing custom metrics for a service or a microservice system.
---

# Observability review

Find what is **missing**, what is **wrong** and what is **noise**. The output is a gap list, not praise.

## How to run

1. Establish scope first: monolith or microservices (§ 0); it changes what belongs here.
2. Read the metric definitions (counters, timers, gauges), the code that emits them, the health probes and any SLO or
   alert config.
3. Score each of the five dimensions: covered, partial or missing.
4. List each gap with the exact metric name and label set to add.
5. Flag every cardinality risk, every metric no alert or SLO consumes (noise), and every metric that belongs to
   another service's domain.

## 0. Scope: the system, not one service

In a microservice system the question is also "does this service own the right metrics". Two failure modes:

**Duplication: a metric that belongs to another service.** Meter where the event occurs, but the source-of-truth
metric lives where the data lives; the owner builds the dashboard and the SLO, others keep at most a thin edge counter.
- Token lifecycle (login, issue, refresh) belongs to the auth service only.
- Reference-data freshness and size belong to the service that holds the reference data.
- Replication lag belongs to the writer, not to every reader.
- A JWT validation reject at a service's edge is that service's own event (one counter, fine); a JWT issuance metric
  there is duplication.

**Inconsistency: one concept, different names, units or labels per service.** Cross-service aggregation breaks when
`http_request_duration` is seconds in one service and milliseconds in another, or `report_type` against `reportType`.
- One naming scheme and base units everywhere (OpenTelemetry semantic conventions or the Micrometer defaults).
- Shared label keys mean the same thing everywhere (`service`, `status`, the tenant or unit key).
- **Trace context propagates across every hop** (W3C `traceparent`), and the same `trace_id` shows in logs and
  metric exemplars. A trace that breaks at a service boundary is the most common microservice gap.
- One central store (one Prometheus or collector, one Grafana), not per-service silos.

The report has a **System** line for duplicated or misplaced metrics and naming drift, apart from the per-service gaps.

## The five dimensions

### 1. Business: does the user get value?

The metric a non-engineer cares about, and almost always the biggest gap.
- End-to-end latency the user feels (queue wait plus processing), not one stage.
- Success ratio of the user-facing outcome (report delivered, payment cleared, message sent).
- Adoption and usage by entity (per type, per org unit, per tenant).
- Waste signals: produced but unused, empty results, retries, abandons.

### 2. Performance: RED on the request path

Rate, Errors, Duration on **every** boundary, each downstream dependency included.
- Rate, a duration histogram and an error counter per endpoint (often free from the framework: confirm it is on).
- **Every external call gets its own RED:** DB, object store, other services, LLM. A timer on "my work" that hides a
  slow dependency misleads.
- Duration as a histogram (p50, p95, p99), never an average or a gauge.

### 3. USE: resource saturation

Utilization, Saturation, Errors: what falls over before latency spikes.
- Thread and connection pools: active against max, queue depth.
- Work queue depth (a real-time gauge) and the oldest item's age.
- JVM heap and GC, CPU, file descriptors: usually free from the agent; confirm they are scraped.

### 4. Errors: typed, not a bare count

- An error counter labelled by a **bounded** `reason` (timeout, validation, downstream_5xx, auth).
- Security signals: auth and JWT rejections, access denied by reason.
- "My fault" apart from "their fault": a downstream 500 is not this service's error rate.

### 5. Hygiene: naming, cardinality, SLO

- **Cardinality:** every label is bounded. Never label by an id, user id, email, national id, job id or a request
  path with ids: it explodes the series count and can leak personal data. Hash or drop.
- **Naming:** a consistent `domain.thing.unit` (or `domain_thing_total`), base units (seconds, bytes), the suffix
  conventions (`_total`, `_seconds`).
- **Register once:** meters are built in the constructor or at startup, never per request (a per-request `Timer`
  lookup is a known Micrometer trap).
- **Every metric earns its place:** no dashboard, alert or SLO consumes it → cut it or wire it.
- **SLO present:** numbers without a target are decoration. Each user-facing SLI has an objective (p95 < N s,
  success ≥ 99%) and a burn-rate alert, not a static threshold alone.
- **Health probes split:** readiness includes the critical dependencies (DB, store); liveness must not, or a slow
  dependency restarts the pod.

## Output

```
## Observability review: <service>

System       [warn]     JWT issuance metric duplicates the auth service; trace_id not propagated to dictionary calls
Business     [partial]  missing end-to-end latency, empty-result counter
Performance  [partial]  DictionaryClient uninstrumented (no RED on an external hop)
USE          [missing]  no async pool saturation gauge
Errors       [ok]
Hygiene      [warn]     no SLO defined; report_type cardinality fine

### Add
- timer  report.job.queue_wait{report_type}     PENDING → PROCESSING gap (the real SLO input)
- timer  report.dictionary.call.duration{op}     external dependency RED
- gauge  report.worker.active / .pool_max        saturation

### Fix
- label by job id or national id: drop it
- define the SLO: p95(queue_wait + generation) < 60 s, success ≥ 99%, burn-rate alert
```

Sources: RED method (Tom Wilkie); USE method (Brendan Gregg); Google SRE four golden signals; SLI → SLO → error
budget with multi-window burn-rate alerts.
