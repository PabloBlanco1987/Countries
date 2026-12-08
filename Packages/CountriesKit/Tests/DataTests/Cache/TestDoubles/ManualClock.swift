import os

/// A clock for the tests of the cache, which stands still until a test moves
/// it.
///
/// Its instants are those of `ContinuousClock`, the clock the app measures
/// time with, so a test checks expiration to the nanosecond and without
/// waiting. The cache reads the clock from its own executor while the test
/// moves it from another task, hence the lock.
final class ManualClock: Sendable {
    private let instant = OSAllocatedUnfairLock(initialState: ContinuousClock.now)

    /// The current instant, which only changes when a test advances the clock.
    var now: ContinuousClock.Instant {
        instant.withLock { $0 }
    }

    /// Moves the clock forwards.
    func advance(by duration: Duration) {
        instant.withLock { $0 += duration }
    }
}
