import CountriesDomain

/// The ``CountryRepository`` of the app. It searches the REST Countries API
/// and remembers each answer for a few minutes.
///
/// A valid cache entry answers a search without touching the network;
/// otherwise the API is asked and its answer replaces the entry.
///
/// The cache holds domain models, mapped once on arrival, and is keyed by the
/// normalized query (" Spain " and "spain" share an entry). Empty results are
/// remembered; errors and cancellations are not, so the next search retries.
///
/// Overlapping searches for the same query are not coalesced: the app never
/// runs two at once, since a new search cancels the previous one.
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

        // Stored even if cancelled meanwhile: it has cost a request and is valid.
        await cache.store(countries, for: query)
        return countries
    }

    /// Asks the API for the countries that match `query`, and translates a
    /// failure of the network into an error of the domain.
    private func fetchCountries(matching query: SearchQuery) async throws -> [Country] {
        do {
            return try await networkClient.send(.countries(matching: query)).countries
        } catch let error as NetworkError {
            // `CancellationError` is not caught: it must reach the caller.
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
