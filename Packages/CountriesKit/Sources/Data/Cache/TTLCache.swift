/// A cache in memory whose entries are valid for a fixed time after they are
/// stored, and count as absent from then on.
///
/// It is an actor because it is shared mutable state.
///
/// Time comes from `ContinuousClock`, not the device date, which can jump, and
/// not `SuspendingClock`, which stops while the device sleeps.
///
/// Deliberately minimal: no size limit and no eviction. An expired entry stays
/// until its key is stored again, which is what a caller does next.
actor TTLCache<Key: Hashable & Sendable, Value: Sendable> {
    private struct Entry {
        let value: Value
        let expiration: ContinuousClock.Instant
    }

    private var entries: [Key: Entry] = [:]
    private let timeToLive: Duration
    private let now: @Sendable () -> ContinuousClock.Instant

    /// - Parameters:
    ///   - timeToLive: How long an entry is valid, counted from when it is stored.
    ///   - now: The current instant. Tests pass a clock they control.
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
