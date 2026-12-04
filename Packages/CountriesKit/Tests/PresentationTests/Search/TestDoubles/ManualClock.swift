import Foundation
import os

/// A clock for the tests of the view model, which stands still until a test
/// moves it.
///
/// A task that sleeps on it stays asleep until a test moves the clock up to
/// the instant the task asked to wake up at, or until the task is cancelled,
/// as on a real clock. A test therefore decides when the debounce of the view
/// model ends, to the millisecond and without waiting.
///
/// The view model sleeps in a task of its own while the test moves the clock
/// from another, hence the lock.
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

        // The cancellation of a task can arrive before the task is asleep or
        // after it. The handler and the task take the lock in the order they
        // come, and whichever comes second finds what the first left there.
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

                // A sleep that ends before it starts: it was cancelled already,
                // or the instant it asked for has passed.
                if let ending {
                    continuation.resume(with: ending)
                }
            }
        } onCancel: {
            // The handler runs as part of `cancel()`. When the call returns,
            // the task is no longer asleep on the clock.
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
    /// It first waits for a task to be asleep on the clock. A test changes the
    /// text and then moves the clock, but the task of the view model only
    /// falls asleep once it gets to run: without the wait, time would pass
    /// before there was anybody to wake up.
    ///
    /// - Throws: `CancellationError` when the test is cancelled while it
    ///   waits. That is how a test that runs out of time ends, instead of
    ///   waiting for ever for a task that never falls asleep.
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

        // The stream ends when a task falls asleep, or when the test is
        // cancelled.
        for await _ in news {}
        try Task.checkCancellation()
    }
}
