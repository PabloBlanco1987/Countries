import CountriesDomain

/// The ``CountryRepository`` of the app. It searches the REST Countries API
/// and remembers each answer for a few minutes.
///
/// A search looks in the cache first, and an entry that is still valid answers
/// it without touching the network. Otherwise the search goes to the API, and
/// its answer replaces whatever the cache held for that query.
///
/// The cache holds countries as the domain models them, not as the API sends
/// them. An entry is then exactly what a search returns, and an answer is
/// mapped once, when it arrives, instead of every time it is used. The key is
/// the query, which is normalized: " Spain " and "spain" share an entry.
///
/// Only answers are remembered. A search without matches is one of them:
/// asking again would spend a request to learn the same. An error or a
/// cancellation is the lack of an answer, and remembering it would keep the
/// next search from trying again.
///
/// Two searches for the same query that overlap both go to the network. The
/// app never runs two searches at once, because a new one cancels the one
/// before, and making them share a request would mean deciding what happens to
/// one when the other is cancelled.
///
/// It is a class because it stands for something shared, the cache, which the
/// app creates once with the repository. It is `Sendable` because nothing in it
/// changes after `init`: the entries are protected by the cache, an actor.
public final class DefaultCountryRepository: CountryRepository {
    private let networkClient: any NetworkClient
    private let cache: TTLCache<SearchQuery, [Country]>

    /// Creates the repository of the app, with a cache of its own.
    public convenience init(networkClient: any NetworkClient) {
        self.init(networkClient: networkClient, cache: TTLCache())
    }

    /// Creates a repository that remembers its answers in `cache`. Tests use it
    /// to give the repository a cache whose clock they control.
    init(networkClient: any NetworkClient, cache: TTLCache<SearchQuery, [Country]>) {
        self.networkClient = networkClient
        self.cache = cache
    }

    public func countries(matching query: SearchQuery) async throws -> [Country] {
        if let cached = await cache.value(for: query) {
            return cached
        }

        let countries = try await fetchCountries(matching: query)

        // Nothing checks here whether the search was cancelled in the meantime.
        // An answer that has arrived is valid for its query whoever stopped
        // waiting for it, and it has already cost a request.
        await cache.store(countries, for: query)
        return countries
    }

    /// Asks the API for the countries that match `query`, and translates a
    /// failure of the network into an error of the domain.
    private func fetchCountries(matching query: SearchQuery) async throws -> [Country] {
        do {
            return try await networkClient.send(.countries(matching: query)).countries
        } catch let error as NetworkError {
            // `CancellationError` is not caught: a cancelled search is not a
            // failed one, and it has to reach the caller as it is.
            throw CountrySearchError(error)
        }
    }
}

// MARK: - Errors

private extension CountrySearchError {
    /// What a failure of the network means to someone searching for countries.
    /// The switch has no `default`, so a new case of ``NetworkError`` does not
    /// compile until its meaning is decided here.
    init(_ error: NetworkError) {
        switch error {
        case .transport:
            // No answer arrived. Whatever the reason, what the user can do is
            // check the connection and search again.
            self = .noConnection
        case .unauthorized:
            // A 401 says that the key is not valid, and a 403 that the API has
            // stopped serving its account, as it does with one that goes well
            // over its monthly quota. Neither is fixed by searching again.
            self = .unauthorized
        case .tooManyRequests:
            self = .tooManyRequests
        case .nonHTTPResponse, .unexpectedStatus, .undecodableBody:
            // The API failed, or answered something the app does not expect
            // from a request it builds itself.
            self = .serviceUnavailable
        }
    }
}
