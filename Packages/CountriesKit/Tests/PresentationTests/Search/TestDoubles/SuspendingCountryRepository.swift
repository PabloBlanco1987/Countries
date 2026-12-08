import CountriesDomain
import Testing

/// A hand-written double of `CountryRepository` whose searches stay in flight
/// until the test says how each one ends.
///
/// By default a cancelled search ends at once with `CancellationError`. After
/// `ignoreCancellation()` it stays in flight, so a test can make it return or
/// fail long after the app stopped waiting. Tests wait for events, never for
/// time. An actor because searches and the test run in different tasks.
actor SuspendingCountryRepository: CountryRepository {
    /// The queries received, in order.
    private(set) var receivedQueries: [SearchQuery] = []

    /// The queries whose search was cancelled while in flight, in order.
    private(set) var cancelledQueries: [SearchQuery] = []

    private var honorsCancellation = true
    private var searchesInFlight: [SearchQuery: CheckedContinuation<[Country], any Error>] = [:]
    private var observers: [AsyncStream<Void>.Continuation] = []

    func countries(matching query: SearchQuery) async throws -> [Country] {
        receivedQueries.append(query)

        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                searchesInFlight[query] = continuation
                notifyObservers()
            }
        } onCancel: {
            // The handler runs wherever the task is cancelled from, outside
            // the actor.
            Task { await self.searchWasCancelled(for: query) }
        }
    }

    private func searchWasCancelled(for query: SearchQuery) {
        cancelledQueries.append(query)
        if honorsCancellation {
            searchesInFlight.removeValue(forKey: query)?.resume(throwing: CancellationError())
        }
        notifyObservers()
    }
}

// MARK: - Driving the searches

extension SuspendingCountryRepository {
    /// From now on, a search whose task is cancelled stays in flight until the
    /// test ends it, as in a repository that ignores cancellation.
    func ignoreCancellation() {
        honorsCancellation = false
    }

    /// Ends the search in flight for `query` with `result`; fails the test if
    /// there is none.
    func finishSearch(for query: SearchQuery, with result: Result<[Country], any Error>) throws {
        let search = try #require(searchesInFlight[query], "No search for \"\(query.value)\" is in flight")

        searchesInFlight[query] = nil
        search.resume(with: result)
    }
}

// MARK: - Waiting for what happens

extension SuspendingCountryRepository {
    /// Returns once a search for `query` is in flight, whether it got there
    /// before or after this call.
    func waitUntilSearchIsInFlight(for query: SearchQuery) async throws {
        try await wait { searchesInFlight[query] != nil }
    }

    /// Returns once the cancellation of a search for `query` has reached the
    /// repository, whether it did before or after this call.
    func waitUntilSearchIsCancelled(for query: SearchQuery) async throws {
        try await wait { cancelledQueries.contains(query) }
    }

    /// Suspends until `condition` holds. Throws `CancellationError` if the test
    /// is cancelled (timed out) while waiting.
    private func wait(until condition: () -> Bool) async throws {
        while !condition() {
            let (news, observer) = AsyncStream.makeStream(of: Void.self)
            observers.append(observer)

            // Ends when something happens here, or the test is cancelled.
            for await _ in news {}
            try Task.checkCancellation()
        }
    }

    private func notifyObservers() {
        for observer in observers {
            observer.finish()
        }
        observers.removeAll()
    }
}
