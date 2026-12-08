import Foundation
import os

/// A clock that stands still until a test moves it. A task sleeping on it wakes
/// when the clock reaches its deadline or the task is cancelled, so a test
/// decides exactly when the debounce ends. The lock is there because the view
/// model and the test use it from different tasks.
final class ManualClock: Clock {
    typealias Instant = ContinuousClock.Instant

    private struct State {
        var now = ContinuousClock.now
        var sleepers: [UUID: Sleeper] = [:]
        var sleepsCancelledBeforeAsleep: Set<UUID> = []
        var sleeperObservers: [AsyncStream<Void>.Continuation] = []
    }

    /// A task asleep on the clock, and the instant it asked to wake up at.
    private struct Sleeper {
        let deadline: Instant
        let continuation: CheckedContinuation<Void, any Error>
    }

    private let state = OSAllocatedUnfairLock(initialState: State())

    /// The current instant, which only changes when a test advances the clock.
    var now: Instant {
        state.withLock { $0.now }
    }

    let minimumResolution = Duration.zero

    /// Whether a task is asleep on the clock, waiting for a test to move it.
    var isATaskAsleep: Bool {
        state.withLock { !$0.sleepers.isEmpty }
    }

    func sleep(until deadline: Instant, tolerance: Duration?) async throws {
        let id = UUID()

        // Cancellation can arrive before or after the task is asleep; whichever
        // comes second finds what the first left under the lock.
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, any Error>) in
                let ending: Result<Void, any Error>? = state.withLock { state in
                    if state.sleepsCancelledBeforeAsleep.remove(id) != nil {
                        return .failure(CancellationError())
                    }
                    if deadline <= state.now {
                        return .success(())
                    }

                    state.sleepers[id] = Sleeper(deadline: deadline, continuation: continuation)
                    for observer in state.sleeperObservers {
                        observer.finish()
                    }
                    state.sleeperObservers.removeAll()
                    return nil
                }

                // Cancelled already, or the deadline has passed.
                if let ending {
                    continuation.resume(with: ending)
                }
            }
        } onCancel: {
            // Runs as part of `cancel()`: afterwards the task is not asleep.
            let sleeper = state.withLock { state in
                let sleeper = state.sleepers.removeValue(forKey: id)
                if sleeper == nil {
                    state.sleepsCancelledBeforeAsleep.insert(id)
                }
                return sleeper
            }
            sleeper?.continuation.resume(throwing: CancellationError())
        }
    }

    /// Moves the clock forwards, and wakes up the tasks whose time has come.
    ///
    /// It first waits for a task to be asleep: the view model's task only
    /// sleeps once it runs, and time must not pass before then. Throws
    /// `CancellationError` if the test is cancelled (timed out) while waiting.
    func advance(by duration: Duration) async throws {
        try await waitUntilATaskIsAsleep()

        let sleepersToWakeUp = state.withLock { state in
            state.now += duration

            let due = state.sleepers.filter { $0.value.deadline <= state.now }
            for id in due.keys {
                state.sleepers[id] = nil
            }
            return Array(due.values)
        }
        for sleeper in sleepersToWakeUp {
            sleeper.continuation.resume()
        }
    }

    private func waitUntilATaskIsAsleep() async throws {
        let (news, observer) = AsyncStream.makeStream(of: Void.self)

        let isATaskAsleep = state.withLock { state in
            guard state.sleepers.isEmpty else { return true }
            state.sleeperObservers.append(observer)
            return false
        }
        guard !isATaskAsleep else { return }

        // Ends when a task falls asleep, or the test is cancelled.
        for await _ in news {}
        try Task.checkCancellation()
    }
}
