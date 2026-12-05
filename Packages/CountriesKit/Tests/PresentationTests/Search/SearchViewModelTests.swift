import CountriesDomain
@testable import CountriesPresentation
import Foundation
import Testing

/// The tests never wait for time to pass. The clock only moves when a test
/// moves it, a search stays in flight until a test ends it, and a test goes on
/// when something has happened: the search has reached the repository, its
/// cancellation has, or its task has finished.
///
/// The time limit is not part of that. It only turns a regression that would
/// leave a test waiting for ever into a failure.
@Suite("SearchViewModel", .timeLimit(.minutes(1)))
@MainActor
struct SearchViewModelTests {
    /// How long the view model waits for the user to stop typing.
    private static let debounce = Duration.milliseconds(350)

    private let clock = ManualClock()
    private let repository = SuspendingCountryRepository()

    /// It has no image to give: asked for one, it says that it is not
    /// available. Only the test that opens a country asks.
    private let flagImageRepository = StubFlagImageRepository(answering: .failure(FlagImageError.unavailable))
    private let viewModel: SearchViewModel

    init() {
        viewModel = SearchViewModel(
            searchCountries: SearchCountriesUseCase(repository: repository),
            flagImageRepository: flagImageRepository,
            clock: clock
        )
    }

    // MARK: - Text that is too short

    @Test("Starts with nothing on screen and nothing on its way")
    func startsIdle() {
        #expect(viewModel.state == .idle)
        #expect(viewModel.searchText.isEmpty)
        #expect(viewModel.searchTask == nil)
    }

    @Test(
        "Does not search for text shorter than the minimum length",
        arguments: ["", " ", "s", "  s  "]
    )
    func doesNotSearchForTextThatIsTooShort(text: String) {
        viewModel.searchText = text

        #expect(viewModel.state == .idle)
        // Without a task there is no search: nothing can reach the repository,
        // now or later.
        #expect(viewModel.searchTask == nil)
    }

    // MARK: - Waiting for the user to stop typing

    @Test("Shows that it is searching from the keystroke, while it still waits for the user to stop typing")
    func showsThatItIsSearchingFromTheKeystroke() {
        viewModel.searchText = "sp"

        #expect(viewModel.state == .loading)
    }

    @Test("Searches once the user has stopped typing for 350 ms, and not before")
    func waitsForTheUserToStopTyping() async throws {
        let query = try searchQuery("sp")
        viewModel.searchText = "sp"

        // Both are required before going on: the next step would wait for ever
        // for a search that woke up early, or that is still asleep.
        try await clock.advance(by: .milliseconds(349))
        try #require(clock.isATaskAsleep, "The search did not wait for 350 ms")
        try await clock.advance(by: .milliseconds(1))
        try #require(!clock.isATaskAsleep, "The search is still waiting after 350 ms")

        try await repository.waitUntilSearchIsInFlight(for: query)
        let receivedQueries = await repository.receivedQueries
        #expect(receivedQueries == [query])
    }

    @Test("Each keystroke starts the wait over, so typing quickly makes a single search: that of the last text")
    func startsTheWaitOverWithEachKeystroke() async throws {
        let lastQuery = try searchQuery("spai")

        viewModel.searchText = "sp"
        try await clock.advance(by: .milliseconds(200))
        viewModel.searchText = "spa"
        try await clock.advance(by: .milliseconds(200))
        viewModel.searchText = "spai"

        // The waits of "sp" and "spa" would be over by now. That of "spai" is
        // one millisecond short, and then it is over.
        try await clock.advance(by: .milliseconds(349))
        try #require(clock.isATaskAsleep, "The last search did not wait for 350 ms")
        try await clock.advance(by: .milliseconds(1))

        try await repository.waitUntilSearchIsInFlight(for: lastQuery)
        let receivedQueries = await repository.receivedQueries
        #expect(receivedQueries == [lastQuery])
    }

    // MARK: - What a search ends in

    @Test("Shows the countries that match, in the order the use case gives them")
    func showsTheCountriesThatMatch() async throws {
        try await search(for: "niger", answering: .success([.named("Nigeria"), .named("Niger")]))

        #expect(viewModel.state == .loaded([.named("Niger"), .named("Nigeria")]))
    }

    @Test("Shows that nothing matches as a state of its own, and not as an empty list")
    func showsThatNothingMatches() async throws {
        try await search(for: "atlantis", answering: .success([]))

        #expect(viewModel.state == .empty)
    }

    @Test(
        "Shows the failure of the search",
        arguments: [
            CountrySearchError.noConnection,
            .tooManyRequests,
            .unauthorized,
            .serviceUnavailable,
        ]
    )
    func showsTheFailureOfTheSearch(error: CountrySearchError) async throws {
        try await search(for: "spain", answering: .failure(error))

        #expect(viewModel.state == .failed(error))
    }

    @Test(
        "Shows an error it does not know as a failure of the service, even a CancellationError that reaches a search nobody cancelled",
        arguments: [UnknownError(), CancellationError()] as [any Error]
    )
    func showsAnUnknownErrorAsAFailureOfTheService(error: any Error) async throws {
        try await search(for: "spain", answering: .failure(error))

        #expect(viewModel.state == .failed(.serviceUnavailable))
    }

    // MARK: - A search that replaces another

    @Test("Stops showing the results of a search the moment the text asks for another")
    func stopsShowingTheResultsOfThePreviousSearch() async throws {
        try await search(for: "spain", answering: .success([.named("Spain")]))
        try #require(viewModel.state == .loaded([.named("Spain")]))

        viewModel.searchText = "spaim"

        #expect(viewModel.state == .loading)
    }

    @Test("A new search cancels the one in flight, and the cancellation reaches the repository")
    func cancelsTheSearchInFlight() async throws {
        let spain = try await putSearchInFlight(for: "spain")
        let replacedSearch = try #require(viewModel.searchTask)

        viewModel.searchText = "france"

        // Required before waiting for the repository: if the task were not
        // cancelled, the cancellation would never get there.
        try #require(replacedSearch.isCancelled)
        try await repository.waitUntilSearchIsCancelled(for: spain)
        let cancelledQueries = await repository.cancelledQueries
        #expect(cancelledQueries == [spain])
    }

    @Test(
        "Shows nothing of a search that was replaced, although it ignores the cancellation and ends later",
        arguments: [
            Result<[Country], any Error>.success([.named("Spain")]),
            .failure(CountrySearchError.noConnection),
        ]
    )
    func showsNothingOfAReplacedSearch(lateEnding: Result<[Country], any Error>) async throws {
        await repository.ignoreCancellation()
        let spain = try await putSearchInFlight(for: "spain")
        let replacedSearch = try #require(viewModel.searchTask)
        let france = try await putSearchInFlight(for: "france")

        try await repository.finishSearch(for: spain, with: lateEnding)
        await replacedSearch.value

        // The screen is still waiting for France, and that is what it gets.
        #expect(viewModel.state == .loading)
        try await repository.finishSearch(for: france, with: .success([.named("France")]))
        await viewModel.searchTask?.value
        #expect(viewModel.state == .loaded([.named("France")]))
    }

    @Test("Shows nothing of a search that was replaced, even when the text is back to what it searched for")
    func showsNothingOfAReplacedSearchForTheSameText() async throws {
        await repository.ignoreCancellation()
        let spain = try await putSearchInFlight(for: "spain")
        let replacedSearch = try #require(viewModel.searchTask)

        viewModel.searchText = "spai"
        viewModel.searchText = "spain"
        try await repository.finishSearch(for: spain, with: .success([.named("Spain")]))
        await replacedSearch.value

        // Those results answer the text on screen, but they come from a search
        // that was called off. The one that replaced it is still waiting for
        // the user to stop typing.
        #expect(viewModel.state == .loading)
    }

    @Test(
        "Leaving the text too short cancels the search in flight and goes back to idle, and nothing that search brings later is shown",
        arguments: ["", "s"]
    )
    func cancelsTheSearchWhenTheTextGetsTooShort(shortText: String) async throws {
        await repository.ignoreCancellation()
        let spain = try await putSearchInFlight(for: "spain")
        let cancelledSearch = try #require(viewModel.searchTask)

        viewModel.searchText = shortText

        #expect(viewModel.state == .idle)
        #expect(viewModel.searchTask == nil)
        try #require(cancelledSearch.isCancelled)
        try await repository.waitUntilSearchIsCancelled(for: spain)

        try await repository.finishSearch(for: spain, with: .success([.named("Spain")]))
        await cancelledSearch.value
        #expect(viewModel.state == .idle)
    }

    // MARK: - Text that changes without changing the search

    @Test(
        "Text that makes the same search as the one on screen starts nothing",
        arguments: ["spain ", " Spain", "SPAIN"]
    )
    func startsNothingForTheSearchOnScreen(equivalentText: String) async throws {
        try await search(for: "spain", answering: .success([.named("Spain")]))
        let searchOnScreen = try #require(viewModel.searchTask)

        viewModel.searchText = equivalentText

        #expect(viewModel.state == .loaded([.named("Spain")]))
        // The same task means that no other search has started.
        #expect(viewModel.searchTask == searchOnScreen)
    }

    @Test("Text that makes the same search as the one still waiting does not start the wait over")
    func doesNotStartTheWaitOverForTheSameSearch() async throws {
        let query = try searchQuery("sp")
        viewModel.searchText = "sp"
        let waitingSearch = try #require(viewModel.searchTask)
        try await clock.advance(by: .milliseconds(200))

        viewModel.searchText = "sp "

        // Required before moving the clock: a new wait would not be over when
        // the first one is, and the search would never start.
        try #require(viewModel.searchTask == waitingSearch)
        try await clock.advance(by: .milliseconds(150))
        try await repository.waitUntilSearchIsInFlight(for: query)
    }

    @Test("Text that makes the same search as the one in flight does not cancel it")
    func doesNotCancelTheSameSearchInFlight() async throws {
        let spain = try await putSearchInFlight(for: "spain")
        let searchInFlight = try #require(viewModel.searchTask)

        viewModel.searchText = "Spain "

        #expect(viewModel.searchTask == searchInFlight)
        #expect(!searchInFlight.isCancelled)
        try await repository.finishSearch(for: spain, with: .success([.named("Spain")]))
        await searchInFlight.value
        #expect(viewModel.state == .loaded([.named("Spain")]))
    }

    // MARK: - Retrying

    @Test("Retrying repeats the search that failed, at once: it does not wait for the user to stop typing")
    func retriesTheFailedSearchAtOnce() async throws {
        let spain = try searchQuery("spain")
        try await search(for: "spain", answering: .failure(CountrySearchError.noConnection))
        try #require(viewModel.state == .failed(.noConnection))

        viewModel.retry()

        #expect(viewModel.state == .loading)
        // The clock has not moved since the search failed: a search that
        // waited on it would never reach the repository.
        try await repository.waitUntilSearchIsInFlight(for: spain)
        try await repository.finishSearch(for: spain, with: .success([.named("Spain")]))
        await viewModel.searchTask?.value
        #expect(viewModel.state == .loaded([.named("Spain")]))
        let receivedQueries = await repository.receivedQueries
        #expect(receivedQueries == [spain, spain])
    }

    @Test(
        "Offers to retry the failures that searching again can fix, and only those",
        arguments: [
            (CountrySearchError.noConnection, true),
            (.tooManyRequests, true),
            (.serviceUnavailable, true),
            (.unauthorized, false),
        ]
    )
    func offersToRetryWhatRetryingCanFix(error: CountrySearchError, canRetry: Bool) async throws {
        try await search(for: "spain", answering: .failure(error))

        #expect(viewModel.canRetry == canRetry)
    }

    @Test("Does not search again for a failure that retrying cannot fix")
    func doesNotRetryWhatRetryingCannotFix() async throws {
        try await search(for: "spain", answering: .failure(CountrySearchError.unauthorized))
        let failedSearch = try #require(viewModel.searchTask)

        viewModel.retry()

        #expect(viewModel.state == .failed(.unauthorized))
        #expect(viewModel.searchTask == failedSearch)
    }

    @Test("Has nothing to retry while no search has failed")
    func hasNothingToRetryWithoutAFailure() async throws {
        try await search(for: "spain", answering: .success([.named("Spain")]))
        let searchOnScreen = try #require(viewModel.searchTask)

        viewModel.retry()

        #expect(!viewModel.canRetry)
        #expect(viewModel.state == .loaded([.named("Spain")]))
        #expect(viewModel.searchTask == searchOnScreen)
    }

    // MARK: - Opening a country

    @Test("Opens the detail of a country with that country, and with the source of flag images of the search")
    func opensTheDetailOfACountry() async throws {
        let flagImageURL = try #require(URL(string: "https://flags.restcountries.com/v5/w640/es.png"))
        let spain = Country(id: "spain", name: "Spain", flagEmoji: "🇪🇸", flagImageURL: flagImageURL)

        let detail = viewModel.detailViewModel(for: spain)
        let requestedURLsBeforeTheScreenAppears = await flagImageRepository.requestedURLs
        await detail.loadFlagImage()

        #expect(detail.name == "Spain")
        #expect(requestedURLsBeforeTheScreenAppears.isEmpty)
        // That the repository of the test was asked, and for this flag, is
        // what tells that the detail got it from the search.
        let requestedURLs = await flagImageRepository.requestedURLs
        #expect(requestedURLs == [flagImageURL])
        #expect(detail.flag == .emoji("🇪🇸"))
    }

    // MARK: - Where the work runs

    /// That the state only changes on the main actor needs no test: the view
    /// model is isolated to it, so anything else does not compile.
    @Test("Searches off the main actor, although the view model lives on it")
    func searchesOffTheMainActor() async throws {
        /// A repository that is synchronous on purpose. It runs wherever its
        /// caller is running, which is what the test wants to know.
        struct Probe: CountryRepository {
            let searches: AsyncStream<Bool>.Continuation

            func countries(matching query: SearchQuery) -> [Country] {
                searches.yield(Thread.isMainThread)
                return []
            }
        }
        let (searchedOnTheMainThread, searches) = AsyncStream.makeStream(of: Bool.self)
        let viewModel = SearchViewModel(
            searchCountries: SearchCountriesUseCase(repository: Probe(searches: searches)),
            flagImageRepository: flagImageRepository,
            clock: clock
        )

        viewModel.searchText = "spain"
        try await clock.advance(by: Self.debounce)

        // The loop ends without a search when the test is cancelled, which is
        // how it ends if the search never reaches the repository.
        for await wasOnTheMainThread in searchedOnTheMainThread {
            #expect(!wasOnTheMainThread)
            break
        }
        try Task.checkCancellation()
    }

    // MARK: - A view model that goes away

    @Test("Cancels the search in flight when the view model goes away")
    func cancelsTheSearchWhenItGoesAway() async throws {
        let spain = try searchQuery("spain")
        weak var viewModelThatWentAway: SearchViewModel?

        // The view model only lives inside this block, as it lives only while
        // its screen does.
        do {
            let viewModel = SearchViewModel(
                searchCountries: SearchCountriesUseCase(repository: repository),
                flagImageRepository: flagImageRepository,
                clock: clock
            )
            viewModelThatWentAway = viewModel

            viewModel.searchText = "spain"
            try await clock.advance(by: Self.debounce)
            try await repository.waitUntilSearchIsInFlight(for: spain)
        }

        // Required before waiting for the repository: a view model that is
        // still alive cancels nothing.
        try #require(viewModelThatWentAway == nil, "The search in flight keeps the view model alive")
        try await repository.waitUntilSearchIsCancelled(for: spain)
    }
}

// MARK: - Helpers

extension SearchViewModelTests {
    /// An error that the domain does not know.
    private struct UnknownError: Error {}

    private func searchQuery(_ text: String) throws -> SearchQuery {
        try #require(SearchQuery(text))
    }

    /// Leaves the search for `text` in flight: types the text, lets the wait
    /// for the user to stop typing pass and waits for the search to reach the
    /// repository.
    @discardableResult
    private func putSearchInFlight(for text: String) async throws -> SearchQuery {
        let query = try searchQuery(text)

        viewModel.searchText = text
        try await clock.advance(by: Self.debounce)
        try await repository.waitUntilSearchIsInFlight(for: query)
        return query
    }

    /// Runs the search for `text` from the keystroke to the screen, with
    /// `result` as the answer of the repository.
    private func search(for text: String, answering result: Result<[Country], any Error>) async throws {
        let query = try await putSearchInFlight(for: text)

        try await repository.finishSearch(for: query, with: result)
        await viewModel.searchTask?.value
    }
}

private extension Country {
    /// A country that is nothing but its name, which is also its identifier.
    static func named(_ name: String) -> Country {
        Country(id: name, name: name)
    }
}
