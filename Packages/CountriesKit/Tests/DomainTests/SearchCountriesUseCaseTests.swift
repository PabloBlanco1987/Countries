import CountriesDomain
import Testing

@Suite("SearchCountriesUseCase")
struct SearchCountriesUseCaseTests {
    // MARK: - Talking to the repository

    @Test("Asks the repository once, for the query it was given")
    func forwardsTheQueryToTheRepository() async throws {
        let query = try #require(SearchQuery("spain"))
        let repository = StubCountryRepository(returning: [])

        _ = try await SearchCountriesUseCase(repository: repository).execute(query)

        let receivedQueries = await repository.receivedQueries
        #expect(receivedQueries == [query])
    }

    @Test("Returns an empty list, not an error, when nothing matches")
    func returnsAnEmptyListWhenNothingMatches() async throws {
        let names = try await namesOfResults(searching: "atlantis", repositoryReturns: [])

        #expect(names.isEmpty)
    }

    @Test(
        "Rethrows the errors of the repository untouched",
        arguments: [
            CountrySearchError.noConnection,
            .tooManyRequests,
            .unauthorized,
            .serviceUnavailable,
        ]
    )
    func rethrowsTheErrorsOfTheRepository(error: CountrySearchError) async throws {
        let query = try #require(SearchQuery("spain"))
        let repository = StubCountryRepository(throwing: error)

        await #expect(throws: error) {
            try await SearchCountriesUseCase(repository: repository).execute(query)
        }
    }

    // MARK: - Relevance

    @Test("Lists names that start with the query before the rest")
    func listsNamesThatStartWithTheQueryFirst() async throws {
        let names = try await namesOfResults(
            searching: "guinea",
            repositoryReturns: ["Equatorial Guinea", "Guinea-Bissau", "Papua New Guinea", "Guinea"]
        )

        #expect(names == ["Guinea", "Guinea-Bissau", "Equatorial Guinea", "Papua New Guinea"])
    }

    @Test("Lists the exact match first")
    func listsTheExactMatchFirst() async throws {
        let names = try await namesOfResults(
            searching: "niger",
            repositoryReturns: ["Nigeria", "Niger"]
        )

        #expect(names == ["Niger", "Nigeria"])
    }

    @Test("Orders each group alphabetically")
    func ordersEachGroupAlphabetically() async throws {
        // Mexico and Tanzania stand for countries the API matches by another
        // name, here the official one: "United Mexican States" and "United
        // Republic of Tanzania".
        let names = try await namesOfResults(
            searching: "united",
            repositoryReturns: ["United States", "Tanzania", "United Kingdom", "Mexico", "United Arab Emirates"]
        )

        #expect(names == ["United Arab Emirates", "United Kingdom", "United States", "Mexico", "Tanzania"])
    }

    @Test(
        "Ignores letter case and diacritics when it ranks and orders",
        arguments: [
            // A diacritic in the name: "Åland Islands" starts with "aland".
            RankingCase(
                query: "aland",
                returned: ["New Zealand", "Åland Islands"],
                expected: ["Åland Islands", "New Zealand"]
            ),
            // A diacritic in the query: "Turkey" starts with "türk".
            RankingCase(
                query: "türk",
                returned: ["Cyprus", "Turkmenistan", "Turkey"],
                expected: ["Turkey", "Turkmenistan", "Cyprus"]
            ),
            // "Å" is ordered as "a", before "lb", and not after every unaccented letter.
            RankingCase(
                query: "al",
                returned: ["Algeria", "Åland Islands", "Albania"],
                expected: ["Åland Islands", "Albania", "Algeria"]
            ),
            // "R" is ordered as "r", after "o", and not before every lowercase letter.
            RankingCase(
                query: "republic",
                returned: ["DR Congo", "Dominican Republic"],
                expected: ["Dominican Republic", "DR Congo"]
            ),
        ]
    )
    func ignoresLetterCaseAndDiacritics(ranking: RankingCase) async throws {
        let names = try await namesOfResults(searching: ranking.query, repositoryReturns: ranking.returned)

        #expect(names == ranking.expected)
    }

    @Test("Gives equal names the same order, whatever order the repository returns them in")
    func ordersEqualNamesDeterministically() async throws {
        let query = try #require(SearchQuery("congo"))
        let first = Country(id: "cd", name: "Congo")
        let second = Country(id: "cg", name: "Congo")

        for returned in [[first, second], [second, first]] {
            let repository = StubCountryRepository(returning: returned)

            let countries = try await SearchCountriesUseCase(repository: repository).execute(query)

            #expect(countries == [first, second])
        }
    }

    // MARK: - Cancellation

    @Test(
        "Propagates CancellationError when the repository honors cancellation",
        .timeLimit(.minutes(1))
    )
    func propagatesCancellationFromTheRepository() async throws {
        let query = try #require(SearchQuery("spain"))
        let repository = SuspendingCountryRepository(honorsCancellation: true)
        let search = Task {
            try await SearchCountriesUseCase(repository: repository).execute(query)
        }

        await repository.waitUntilSearchIsSuspended()
        search.cancel()
        await repository.resumeSearch(returning: [Country(id: "es", name: "Spain")])

        await #expect(throws: CancellationError.self) {
            try await search.value
        }
    }

    @Test(
        "Delivers no results for a cancelled search, even if the repository returns them",
        .timeLimit(.minutes(1))
    )
    func deliversNoResultsForACancelledSearch() async throws {
        let query = try #require(SearchQuery("spain"))
        let repository = SuspendingCountryRepository(honorsCancellation: false)
        let search = Task {
            try await SearchCountriesUseCase(repository: repository).execute(query)
        }

        await repository.waitUntilSearchIsSuspended()
        search.cancel()
        await repository.resumeSearch(returning: [Country(id: "es", name: "Spain")])

        await #expect(throws: CancellationError.self) {
            try await search.value
        }
    }
}

// MARK: - Helpers

extension SearchCountriesUseCaseTests {
    /// A search and the order in which its results are expected.
    struct RankingCase: Sendable, CustomTestStringConvertible {
        let query: String
        let returned: [String]
        let expected: [String]

        var testDescription: String { "\"\(query)\" among \(returned)" }
    }

    /// Searches for `text` against a repository that returns a country for each
    /// of `names`, and returns the names in the order the use case delivers them.
    private func namesOfResults(
        searching text: String,
        repositoryReturns names: [String]
    ) async throws -> [String] {
        let query = try #require(SearchQuery(text))
        let repository = StubCountryRepository(returning: names.map { Country(id: $0, name: $0) })

        return try await SearchCountriesUseCase(repository: repository).execute(query).map(\.name)
    }
}
