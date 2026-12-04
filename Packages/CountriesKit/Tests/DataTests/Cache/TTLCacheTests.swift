@testable import CountriesData
import Testing

@Suite("TTLCache")
struct TTLCacheTests {
    private let clock = ManualClock()

    // MARK: - Storing and reading

    @Test("Returns the value it stored for a key")
    func returnsTheStoredValue() async {
        let cache = makeCache()
        await cache.store("Madrid", for: "spain")

        let value = await cache.value(for: "spain")

        #expect(value == "Madrid")
    }

    @Test("Returns nothing for a key it never stored")
    func returnsNothingForAnUnknownKey() async {
        let cache = makeCache()
        await cache.store("Madrid", for: "spain")

        let value = await cache.value(for: "france")

        #expect(value == nil)
    }

    // MARK: - Expiration

    @Test(
        "Keeps an entry until its time to live has passed, and counts it as absent from that exact instant on",
        arguments: [
            (Duration.zero, true),
            (.seconds(30), true),
            (.seconds(60) - .nanoseconds(1), true),
            (.seconds(60), false),
            (.seconds(60) + .nanoseconds(1), false),
            (.seconds(24 * 60 * 60), false),
        ]
    )
    func expiresAnEntryAfterItsTimeToLive(elapsed: Duration, isStillValid: Bool) async {
        let cache = makeCache(timeToLive: .seconds(60))
        await cache.store("Madrid", for: "spain")

        clock.advance(by: elapsed)
        let value = await cache.value(for: "spain")

        #expect(value == (isStillValid ? "Madrid" : nil))
    }

    @Test("Keeps entries for five minutes by default")
    func keepsEntriesForFiveMinutesByDefault() async {
        let cache = TTLCache<String, String>(now: { [clock] in clock.now })
        await cache.store("Madrid", for: "spain")

        clock.advance(by: .seconds(5 * 60) - .nanoseconds(1))
        let valueBeforeFiveMinutes = await cache.value(for: "spain")
        clock.advance(by: .nanoseconds(1))
        let valueAtFiveMinutes = await cache.value(for: "spain")

        #expect(valueBeforeFiveMinutes == "Madrid")
        #expect(valueAtFiveMinutes == nil)
    }

    @Test("Storing a key again replaces its value and starts its time to live over")
    func replacesAnEntryAndRestartsItsTimeToLive() async {
        let cache = makeCache(timeToLive: .seconds(60))
        await cache.store("Madrid", for: "spain")

        clock.advance(by: .seconds(40))
        await cache.store("Barcelona", for: "spain")
        clock.advance(by: .seconds(40))
        let valueWithinTheSecondLife = await cache.value(for: "spain")
        clock.advance(by: .seconds(20))
        let valueAfterTheSecondLife = await cache.value(for: "spain")

        #expect(valueWithinTheSecondLife == "Barcelona")
        #expect(valueAfterTheSecondLife == nil)
    }

    @Test("Each entry expires on its own time, whatever happens to the others")
    func expiresEachEntryOnItsOwn() async {
        let cache = makeCache(timeToLive: .seconds(60))
        await cache.store("Madrid", for: "spain")
        clock.advance(by: .seconds(40))
        await cache.store("Paris", for: "france")

        clock.advance(by: .seconds(20))
        let spain = await cache.value(for: "spain")
        let france = await cache.value(for: "france")

        #expect(spain == nil)
        #expect(france == "Paris")
    }
}

// MARK: - Helpers

extension TTLCacheTests {
    /// A cache that reads the time from the clock of the test.
    private func makeCache(timeToLive: Duration = .seconds(60)) -> TTLCache<String, String> {
        TTLCache(timeToLive: timeToLive, now: { [clock] in clock.now })
    }
}
