@testable import CountriesData
import CountriesDomain
import Foundation
import Testing

@Suite("DefaultCountryRepository")
struct DefaultCountryRepositoryTests {
    /// How long the repository remembers an answer.
    private static let timeToLive = Duration.seconds(5 * 60)

    private let clock = ManualClock()

    // MARK: - Searching

    @Test("Asks the network and returns the countries of its answer, as the domain models them")
    func returnsTheCountriesOfTheAnswer() async throws {
        let client = StubNetworkClient(answering: .success(.listing("Guinea", "Guinea-Bissau")))
        let repository = makeRepository(client)

        let countries = try await repository.countries(matching: searchQuery("guinea"))

        #expect(countries == [.listed("Guinea"), .listed("Guinea-Bissau")])
        let requestCount = await client.requestCount
        #expect(requestCount == 1)
    }

    // MARK: - Cache

    @Test("Answers a search it has already made from the cache, without touching the network")
    func answersARepeatedSearchFromTheCache() async throws {
        let client = StubNetworkClient(answering: .success(.listing("Spain")))
        let repository = makeRepository(client)

        let first = try await repository.countries(matching: searchQuery("spain"))
        clock.advance(by: Self.timeToLive - .nanoseconds(1))
        let second = try await repository.countries(matching: searchQuery("spain"))

        #expect(first == [.listed("Spain")])
        #expect(second == [.listed("Spain")])
        let requestCount = await client.requestCount
        #expect(requestCount == 1)
    }

    @Test("Goes back to the network once an entry has expired, and remembers the new answer instead")
    func refreshesAnExpiredEntry() async throws {
        let client = StubNetworkClient(
            answering: .success(.listing("Guinea")), .success(.listing("Guinea", "Guinea-Bissau"))
        )
        let repository = makeRepository(client)
        _ = try await repository.countries(matching: searchQuery("guinea"))

        clock.advance(by: Self.timeToLive)
        let refreshed = try await repository.countries(matching: searchQuery("guinea"))
        // The new entry has a life of its own, counted from the refresh.
        clock.advance(by: Self.timeToLive - .nanoseconds(1))
        let cached = try await repository.countries(matching: searchQuery("guinea"))

        #expect(refreshed == [.listed("Guinea"), .listed("Guinea-Bissau")])
        #expect(cached == [.listed("Guinea"), .listed("Guinea-Bissau")])
        let requestCount = await client.requestCount
        #expect(requestCount == 2)
    }

    @Test("Texts that are the same search once normalized share an entry")
    func sharesAnEntryBetweenEquivalentTexts() async throws {
        let client = StubNetworkClient(answering: .success(.listing("Spain")))
        let repository = makeRepository(client)

        let first = try await repository.countries(matching: searchQuery(" Spain "))
        let second = try await repository.countries(matching: searchQuery("spain"))

        #expect(first == [.listed("Spain")])
        #expect(second == [.listed("Spain")])
        let requestCount = await client.requestCount
        #expect(requestCount == 1)
    }

    @Test("Keeps the answer of each query apart, and never answers one with the entry of another")
    func keepsTheAnswerOfEachQueryApart() async throws {
        let client = StubNetworkClient(answering: .success(.listing("Spain")), .success(.listing("France")))
        let repository = makeRepository(client)

        let spain = try await repository.countries(matching: searchQuery("spain"))
        let france = try await repository.countries(matching: searchQuery("france"))
        let spainAgain = try await repository.countries(matching: searchQuery("spain"))
        let franceAgain = try await repository.countries(matching: searchQuery("france"))

        #expect(spain == [.listed("Spain")])
        #expect(france == [.listed("France")])
        #expect(spainAgain == [.listed("Spain")])
        #expect(franceAgain == [.listed("France")])
        let requestCount = await client.requestCount
        #expect(requestCount == 2)
    }

    @Test("Remembers a search without matches, which is an answer like any other")
    func cachesASearchWithoutMatches() async throws {
        let client = StubNetworkClient(answering: .success(.listing()))
        let repository = makeRepository(client)

        let first = try await repository.countries(matching: searchQuery("atlantis"))
        let second = try await repository.countries(matching: searchQuery("atlantis"))

        #expect(first.isEmpty)
        #expect(second.isEmpty)
        let requestCount = await client.requestCount
        #expect(requestCount == 1)
    }

    @Test("Does not remember an error: the next search goes back to the network")
    func doesNotCacheAnError() async throws {
        let client = StubNetworkClient(
            answering: .failure(NetworkError.transport(.notConnectedToInternet)), .success(.listing("Spain"))
        )
        let repository = makeRepository(client)

        await #expect(throws: CountrySearchError.noConnection) {
            try await repository.countries(matching: searchQuery("spain"))
        }
        let countries = try await repository.countries(matching: searchQuery("spain"))

        #expect(countries == [.listed("Spain")])
        let requestCount = await client.requestCount
        #expect(requestCount == 2)
    }

    // MARK: - Errors

    @Test(
        "Translates each failure of the network into the error of the domain that tells the user what to do",
        arguments: [
            (NetworkError.transport(.notConnectedToInternet), CountrySearchError.noConnection),
            (.transport(.timedOut), .noConnection),
            (.transport(.cannotFindHost), .noConnection),
            (
                .unauthorized(
                    statusCode: 401,
                    errors: [APIError(code: "general.auth_key_not_found", message: "No matching authorization key found.")]
                ),
                .unauthorized
            ),
            (.unauthorized(statusCode: 403, errors: []), .unauthorized),
            (.tooManyRequests, .tooManyRequests),
            (.nonHTTPResponse, .serviceUnavailable),
            (.unexpectedStatus(statusCode: 400, errors: []), .serviceUnavailable),
            (.unexpectedStatus(statusCode: 500, errors: []), .serviceUnavailable),
            (.undecodableBody(reason: "The data is not valid JSON."), .serviceUnavailable),
        ]
    )
    func translatesTheFailuresOfTheNetwork(failure: NetworkError, error: CountrySearchError) async throws {
        let client = StubNetworkClient(answering: .failure(failure))
        let repository = makeRepository(client)

        await #expect(throws: error) {
            try await repository.countries(matching: searchQuery("spain"))
        }
    }

    // MARK: - Cancellation

    @Test(
        "A search cancelled while its request is in flight throws CancellationError, and nothing is remembered",
        .timeLimit(.minutes(1))
    )
    func doesNotCacheACancelledSearch() async throws {
        let query = try searchQuery("spain")
        let client = SuspendingNetworkClient(answering: .listing("Spain"), honorsCancellation: true)
        let cache = TTLCache<SearchQuery, [Country]>()
        let repository = DefaultCountryRepository(networkClient: client, cache: cache)
        let search = Task {
            try await repository.countries(matching: query)
        }

        await client.waitUntilRequestIsInFlight()
        search.cancel()
        await client.finishRequest()

        await #expect(throws: CancellationError.self) {
            try await search.value
        }
        let cached = await cache.value(for: query)
        #expect(cached == nil)
    }

    @Test(
        "An answer that arrives although its search was cancelled is remembered: it has already cost a request",
        .timeLimit(.minutes(1))
    )
    func cachesAnAnswerThatArrivesAfterCancellation() async throws {
        let query = try searchQuery("spain")
        let client = SuspendingNetworkClient(answering: .listing("Spain"), honorsCancellation: false)
        let cache = TTLCache<SearchQuery, [Country]>()
        let repository = DefaultCountryRepository(networkClient: client, cache: cache)
        let search = Task {
            try await repository.countries(matching: query)
        }

        await client.waitUntilRequestIsInFlight()
        search.cancel()
        await client.finishRequest()

        // Whether a cancelled search still delivers is not for the repository
        // to say: the use case throws its results away.
        _ = await search.result
        let cached = await cache.value(for: query)
        #expect(cached == [.listed("Spain")])
    }

    // MARK: - End to end, against answers of the real API

    @Test("Searches through the network layer of the app, and reads and remembers a real answer")
    func searchesThroughTheNetworkLayerOfTheApp() async throws {
        let server = try StubServer(answering: .http(status: 200, body: Fixture.searchUnited.text()))
        let repository = DefaultCountryRepository(networkClient: try server.makeClient())

        let countries = try await repository.countries(matching: searchQuery("United"))
        let cached = try await repository.countries(matching: searchQuery("united"))

        #expect(countries.map(\.name) == [
            "Mexico",
            "Tanzania",
            "United Arab Emirates",
            "United Kingdom",
            "United States",
            "United States Minor Outlying Islands",
            "United States Virgin Islands",
        ])
        #expect(cached == countries)
        #expect(server.requests.count == 1)
    }

    @Test("A search without matches reaches the domain as an empty list, and not as an error")
    func readsARealAnswerWithoutMatchesAsAnEmptyList() async throws {
        let server = try StubServer(answering: .http(status: 200, body: Fixture.searchNoResults.text()))
        let repository = DefaultCountryRepository(networkClient: try server.makeClient())

        let countries = try await repository.countries(matching: searchQuery("zzzzqqqq"))

        #expect(countries.isEmpty)
    }

    @Test("The real answer to an invalid key is read by the network layer and reported as unauthorized")
    func reportsARealInvalidKeyAsUnauthorized() async throws {
        let server = try StubServer(answering: .http(status: 401, body: Fixture.errorInvalidKey.text()))
        let client = try server.makeClient()
        let query = try searchQuery("spain")

        await #expect(
            throws: NetworkError.unauthorized(
                statusCode: 401,
                errors: [APIError(code: "general.auth_key_not_found", message: "No matching authorization key found.")]
            )
        ) {
            try await client.send(.countries(matching: query))
        }
        await #expect(throws: CountrySearchError.unauthorized) {
            try await DefaultCountryRepository(networkClient: client).countries(matching: query)
        }
    }
}

// MARK: - Helpers

extension DefaultCountryRepositoryTests {
    /// A repository that talks to `client`, with a cache that reads the time
    /// from the clock of the test.
    private func makeRepository(_ client: any NetworkClient) -> DefaultCountryRepository {
        DefaultCountryRepository(networkClient: client, cache: TTLCache(now: { [clock] in clock.now }))
    }

    private func searchQuery(_ text: String) throws -> SearchQuery {
        try #require(SearchQuery(text))
    }
}
