import CountriesDomain

/// A hand-written double of `CountryRepository` that answers every search with
/// the same canned result and records the queries it receives.
///
/// It is an actor because a repository is shared across tasks: the recorded
/// queries need protection, and the compiler checks it.
actor StubCountryRepository: CountryRepository {
    private(set) var receivedQueries: [SearchQuery] = []
    private let result: Result<[Country], any Error>

    init(returning countries: [Country]) {
        result = .success(countries)
    }

    init(throwing error: any Error) {
        result = .failure(error)
    }

    func countries(matching query: SearchQuery) async throws -> [Country] {
        receivedQueries.append(query)
        return try result.get()
    }
}
