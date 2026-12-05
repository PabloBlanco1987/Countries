/// A cache in memory whose entries are valid for a fixed time after they are
/// stored, and count as absent from then on.
///
/// It is an actor because a cache is shared, mutable state: requests read and
/// write it from whichever task they run in, and the compiler checks that they
/// take turns.
///
/// Time is measured with `ContinuousClock` and not with the date of the device.
/// The date jumps, forwards or backwards, whenever the user or the network sets
/// it, and an entry would expire too early or outlive its time. A continuous
/// clock only moves forwards, and it does not stop while the device sleeps,
/// which `SuspendingClock` does: an entry stored before the phone spent an hour
/// locked has expired when the user comes back to the app.
///
/// The cache does only what the app needs. It has no size limit and evicts
/// nothing: it lives for one run of the app and holds one small entry for each
/// different key. An expired entry stays in memory until its key is stored
/// again, which is what a caller that finds it expired does next.
actor TTLCache<Key: Hashable & Sendable, Value: Sendable> {
    private struct Entry {
        let value: Value
        let expiration: ContinuousClock.Instant
    }

    private var entries: [Key: Entry] = [:]
    private let timeToLive: Duration
    private let now: @Sendable () -> ContinuousClock.Instant

    /// - Parameters:
    ///   - timeToLive: How long an entry is valid for, counted from the moment
    ///     it is stored.
    ///   - now: The current instant. By default it is read from the clock of
    ///     the system; tests pass a clock that only moves when they say so, and
    ///     check expiration without waiting. A closure is enough because the
    ///     cache only ever asks what time it is: the `Clock` protocol would
    ///     also require a clock of the tests to know how to sleep.
    init(
        timeToLive: Duration = .seconds(5 * 60),
        now: @escaping @Sendable () -> ContinuousClock.Instant = { ContinuousClock.now }
    ) {
        self.timeToLive = timeToLive
        self.now = now
    }

    /// The value stored for `key`, or `nil` when there is none or it has
    /// expired. An entry is valid while less than the time to live has passed
    /// since it was stored: at that exact instant it has already expired.
    func value(for key: Key) -> Value? {
        guard let entry = entries[key], now() < entry.expiration else { return nil }
        return entry.value
    }

    /// Stores `value` for `key`, valid from now for the time to live of the
    /// cache. It replaces the value the key had, if any.
    func store(_ value: Value, for key: Key) {
        entries[key] = Entry(value: value, expiration: now().advanced(by: timeToLive))
    }
}
