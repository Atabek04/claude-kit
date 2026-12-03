# Write mode: patterns

The project's existing tests win over these patterns; read 2-3 of the same type first. How each test is built (one
behaviour, AAA, literals, no sleep) is `rules/testing.md`; this file adds only the three test types.

## Unit: mocks, no app context

For pure logic and orchestration.

```kotlin
class RetryPolicyTest {

    private val clock = Clock.fixed(Instant.parse("2026-01-14T10:00:00Z"), ZoneOffset.UTC)
    private val repository = mockk<AttemptRepository>(relaxed = true)
    private val policy = RetryPolicy(repository, clock, maxAttempts = 3)

    @Test
    fun `attempt beyond the max is rejected and nothing is saved`() {
        every { repository.count(any()) } returns 3

        assertThrows<AttemptsExhaustedException> { policy.next("order-1") }
        verify(exactly = 0) { repository.save(any()) }
    }
}
```

- Stub only what the test cares about; a non-relaxed mock when an unstubbed call must fail loudly.
- `verify(exactly = 0)` proves a path was not taken; `verify` alone only checks an outbound effect, never the result.
- Time comes from an injected `Clock`, never `Instant.now()`.

## Integration: real database, real migrations

For real SQL, the schema, an atomic conditional update. The database is never mocked; external HTTP clients are
(`@MockkBean`, `@MockitoBean`, a WireMock stub).

- Extend the project's integration base class and use its seed helpers; no hand-rolled inserts.
- Assert committed state (the row, the counter) as well as the return value.
- No new context: a property override or an extra bean in one class starts a second application context.

## Concurrency: racing threads

Every capacity or status path that must not lose an update gets a race. A latch makes the threads fire together; a
plain loop runs mostly serially and proves nothing.

```kotlin
private fun race(attempts: List<() -> Unit>): Int {
    val pool = Executors.newFixedThreadPool(attempts.size)
    val ready = CountDownLatch(attempts.size)
    val start = CountDownLatch(1)
    val succeeded = AtomicInteger()
    try {
        attempts.forEach { attempt ->
            pool.submit {
                ready.countDown(); start.await()
                runCatching(attempt).onSuccess { succeeded.incrementAndGet() }
            }
        }
        ready.await(); start.countDown()
        pool.shutdown(); pool.awaitTermination(30, TimeUnit.SECONDS)
    } finally { pool.shutdownNow() }
    return succeeded.get()
}

@Test
fun `50 racers on stock of 10 yield exactly 10 reservations`() {
    val item = seedItem(stock = 10)

    val succeeded = race((1..50).map { { orders.reserve(item.id, "buyer-$it") } })

    assertEquals(10, succeeded)
    assertEquals(0, stockOf(item.id))
}
```

Assert both the success count and the committed state: they must agree and never pass the limit.

## Rejected on sight

- The only assertion is not-null or "does not throw".
- The expected value recomputed with the production formula.
- Mock setup longer than half the test: an integration test is simpler and more honest.
- `@Disabled` left in: silent coverage loss that reads as green.
