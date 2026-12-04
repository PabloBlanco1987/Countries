import CountriesDomain

/// A hand-written double of `CountryRepository` whose search stays suspended
/// until the test resumes it.
///
/// It lets a test cancel a search at a known point, while the repository is
/// working, without sleeping or guessing how long anything takes. Both sides
/// wait on continuations, and the actor orders them: a call from the test runs
/// only once the search has let go of the actor, that is, once it is suspended.
actor SuspendingCountryRepository: CountryRepository {
    private let honorsCancellation: Bool
    private var suspendedSearch: CheckedContinuation<[Country], Never>?
    private var suspensionObserver: CheckedContinuation<Void, Never>?

    /// - Parameter honorsCancellation: Whether the search, once resumed, checks
    ///   that its task is still alive, as a well-behaved repository does, or
    ///   returns its results regardless.
    init(honorsCancellation: Bool) {
        self.honorsCancellation = honorsCancellation
    }

    func countries(matching query: SearchQuery) async throws -> [Country] {
        // The continuation does not react to cancellation: only the test resumes it.
        let countries = await withCheckedContinuation { continuation in
            suspendedSearch = continuation
            suspensionObserver?.resume()
            suspensionObserver = nil
        }

        if honorsCancellation {
            try Task.checkCancellation()
        }
        return countries
    }

    /// Returns once a search is suspended inside the repository, whether it got
    /// there before or after this call.
    func waitUntilSearchIsSuspended() async {
        guard suspendedSearch == nil else { return }
        await withCheckedContinuation { suspensionObserver = $0 }
    }

    /// Lets the suspended search continue, with `countries` as its results.
    func resumeSearch(returning countries: [Country]) {
        suspendedSearch?.resume(returning: countries)
        suspendedSearch = nil
    }
}
