import CountriesDomain
import Observation

/// The state of the search screen, and the one place that decides when a
/// search runs and whether what it found still matters.
///
/// What the screen shows always describes the text of the search field as it
/// is now. The moment the text asks for a different search, the results of the
/// one before leave the screen, and whatever that search ends in is never
/// shown: not its results and not its error.
///
/// At most one task searches at any time. Starting a search cancels the one in
/// progress, and the wait for the user to stop typing happens inside the task,
/// so the next keystroke cancels the wait and the request the same way.
///
/// The view model lives on the main actor, where the views read it. The search
/// itself runs off it, because the use case is not isolated to any actor.
///
/// Only the type and its initializer are public, which is all the app needs to
/// create the screen. The rest is for the views of this module.
@MainActor
@Observable
public final class SearchViewModel {
    /// What the search screen shows.
    enum State: Equatable {
        /// There is nothing to search for: the text is shorter than a search
        /// needs.
        case idle

        /// The search for the current text is on its way. It is waiting either
        /// for the user to stop typing or for its answer.
        case loading

        /// The countries that match the current text, the most relevant first.
        /// There is at least one.
        case loaded([Country])

        /// The search worked and no country matches.
        case empty

        /// The search failed.
        case failed(CountrySearchError)
    }

    /// How long the user has to stop typing for before the search runs: long
    /// enough to finish a word, short enough not to feel like a delay. Without
    /// it, every keystroke would make a request whose answer the next
    /// keystroke throws away.
    private static let debounce = Duration.milliseconds(350)

    /// What the screen shows. It always describes ``searchText`` as it is now.
    private(set) var state = State.idle

    /// The text of the search field. Changing it is what starts a search,
    /// replaces it or cancels it, so nothing can change the text and forget to
    /// tell the view model.
    var searchText = "" {
        didSet { searchTextDidChange(from: oldValue) }
    }

    /// The task of the search that ``state`` describes, whether it is still
    /// running or has finished, or `nil` while there is nothing to search for.
    ///
    /// It is not observed, because no view reads it and `deinit` has to: an
    /// observed property is isolated to the main actor, and `deinit` is not.
    /// It is not private either, so that tests can wait for a search to
    /// finish.
    @ObservationIgnored private(set) var searchTask: Task<Void, Never>?

    private let searchCountries: SearchCountriesUseCase
    private let flagImageRepository: any FlagImageRepository
    private let clock: any Clock<Duration>

    /// Creates the view model of the app, which measures the wait for the user
    /// to stop typing with the clock of the system.
    ///
    /// - Parameters:
    ///   - searchCountries: The search.
    ///   - flagImageRepository: Where the detail of a country gets the image
    ///     of its flag from. The search does not use it: it passes it on to
    ///     each detail it opens.
    public convenience init(searchCountries: SearchCountriesUseCase, flagImageRepository: any FlagImageRepository) {
        self.init(searchCountries: searchCountries, flagImageRepository: flagImageRepository, clock: ContinuousClock())
    }

    /// Creates a view model that waits on `clock`. Tests use it to pass a
    /// clock that only moves when they say so, and never wait for real.
    ///
    /// The cache of the data layer takes a closure that tells the time,
    /// because it only ever asks what time it is. The view model has to sleep,
    /// and sleeping is what the `Clock` protocol is for.
    init(
        searchCountries: SearchCountriesUseCase,
        flagImageRepository: any FlagImageRepository,
        clock: any Clock<Duration>
    ) {
        self.searchCountries = searchCountries
        self.flagImageRepository = flagImageRepository
        self.clock = clock
    }

    /// The view model owns its task. When the screen goes away, a search that
    /// nobody is waiting for is cancelled rather than left to finish.
    deinit {
        searchTask?.cancel()
    }
}

// MARK: - Retrying

extension SearchViewModel {
    /// Whether searching again can fix the failure on screen. The screen only
    /// offers to retry when it can.
    ///
    /// The switch has no `default`, so a new case of ``CountrySearchError``
    /// does not compile until someone decides whether retrying helps.
    var canRetry: Bool {
        guard case let .failed(error) = state else { return false }

        switch error {
        case .noConnection, .tooManyRequests, .serviceUnavailable:
            return true
        case .unauthorized:
            // The service rejected the key of the app, and it will reject it
            // again however many times the user asks.
            return false
        }
    }

    /// Repeats the search that failed. It starts at once: the user has asked
    /// for it, so there is no typing to wait for.
    func retry() {
        // The failure on screen is that of the current text, so the search to
        // repeat is the one this text makes.
        guard canRetry, let query = SearchQuery(searchText) else { return }

        startSearch(for: query, debounced: false)
    }
}

// MARK: - Opening a country

extension SearchViewModel {
    /// The view model of the detail of `country`, one of the results.
    ///
    /// A detail is opened from the search, so the view model of the search is
    /// the one that knows what a detail needs: the country, which the list
    /// already has, and where the image of its flag comes from. Creating it
    /// asks for nothing.
    func detailViewModel(for country: Country) -> CountryDetailViewModel {
        CountryDetailViewModel(country: country, flagImageRepository: flagImageRepository)
    }
}

// MARK: - Searching

private extension SearchViewModel {
    func searchTextDidChange(from oldText: String) {
        let query = SearchQuery(searchText)

        // Text can change without changing the search: a space at the end,
        // another capitalization. The search on screen or on its way stands,
        // and nothing starts over.
        guard query != SearchQuery(oldText) else { return }

        if let query {
            startSearch(for: query, debounced: true)
        } else {
            // The text is now too short to search for. The search that was on
            // its way is cancelled, and nothing it brings later is shown.
            searchTask?.cancel()
            searchTask = nil
            state = .idle
        }
    }

    /// Starts the search for `query` in a task of its own, which takes the
    /// place of the one before.
    ///
    /// - Parameter debounced: Whether the search first waits for the user to
    ///   stop typing.
    func startSearch(for query: SearchQuery, debounced: Bool) {
        // A new search cancels the one in progress: its request, or its wait
        // when it has not got that far.
        searchTask?.cancel()

        // From this moment the results on screen belong to another search, so
        // they leave now and not when the new ones arrive.
        state = .loading

        // The task holds the view model weakly: the view model owns the task,
        // and a search still running must not keep the screen alive.
        searchTask = Task { [weak self, searchCountries, clock] in
            let outcome: State
            do {
                if debounced {
                    try await clock.sleep(for: Self.debounce)
                }
                let countries = try await searchCountries.execute(query)
                outcome = countries.isEmpty ? .empty : .loaded(countries)
            } catch {
                outcome = .failed(error as? CountrySearchError ?? .serviceUnavailable)
            }

            // A search that was replaced has nothing to show, however it
            // ended. Cancelling asks it to stop, but cannot keep it from
            // getting here. A repository can ignore the cancellation and fail
            // later, and the use case passes that error on as it is. And a
            // search can finish well and be replaced while its results travel
            // back to the main actor.
            //
            // Results and errors both leave through this one check. It runs on
            // the main actor, as `cancel()` does, so no search can be replaced
            // between the check and the assignment.
            guard !Task.isCancelled else { return }
            self?.state = outcome
        }
    }
}
