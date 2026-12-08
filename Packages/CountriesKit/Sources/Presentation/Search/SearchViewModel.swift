import CountriesDomain
import Observation

/// The state of the search screen, and the one place that decides when a
/// search runs and whether what it found still matters.
///
/// What the screen shows always describes the current text. When the text asks
/// for a different search, the previous results leave the screen and nothing
/// the replaced search ends in is shown, neither results nor error.
///
/// At most one task searches at a time. Starting a search cancels the previous
/// one, and the debounce wait lives inside the task, so a keystroke cancels the
/// wait and the request alike.
@MainActor
@Observable
public final class SearchViewModel {
    /// What the search screen shows.
    enum State: Equatable {
        /// There is nothing to search for: the text is shorter than a search
        /// needs.
        case idle

        /// The search for the current text is waiting for the user to stop
        /// typing, or for its answer.
        case loading

        /// The countries that match the current text, the most relevant first.
        /// There is at least one.
        case loaded([Country])

        /// The search worked and no country matches.
        case empty

        /// The search failed.
        case failed(CountrySearchError)
    }

    /// How long the user must stop typing before the search runs. Saves a
    /// request per keystroke, and the free API plan has few.
    private static let debounce = Duration.milliseconds(350)

    /// What the screen shows. It always describes ``searchText`` as it is now.
    private(set) var state = State.idle

    /// The text of the search field. Changing it is what starts a search,
    /// replaces it or cancels it, so nothing can change the text and forget to
    /// tell the view model.
    var searchText = "" {
        didSet { searchTextDidChange(from: oldValue) }
    }

    /// The task of the search that ``state`` describes, or `nil` while there is
    /// nothing to search for. Not observed because `deinit` reads it, and not
    /// private so that tests can wait for it.
    @ObservationIgnored private(set) var searchTask: Task<Void, Never>?

    private let searchCountries: SearchCountriesUseCase
    private let flagImageRepository: any FlagImageRepository
    private let clock: any Clock<Duration>

    /// Creates the view model of the app, which debounces with the system clock.
    ///
    /// - Parameter flagImageRepository: Not used by the search; it is passed on
    ///   to each detail screen it opens.
    public convenience init(searchCountries: SearchCountriesUseCase, flagImageRepository: any FlagImageRepository) {
        self.init(searchCountries: searchCountries, flagImageRepository: flagImageRepository, clock: ContinuousClock())
    }

    /// Creates a view model that waits on `clock`. Tests pass a clock that only
    /// moves when they say so.
    init(
        searchCountries: SearchCountriesUseCase,
        flagImageRepository: any FlagImageRepository,
        clock: any Clock<Duration>
    ) {
        self.searchCountries = searchCountries
        self.flagImageRepository = flagImageRepository
        self.clock = clock
    }

    /// A search nobody is waiting for is cancelled when the screen goes away.
    deinit {
        searchTask?.cancel()
    }
}

// MARK: - Retrying

extension SearchViewModel {
    /// Whether searching again can fix the failure on screen. The switch has no
    /// `default`, so a new error case forces a decision here.
    var canRetry: Bool {
        guard case let .failed(error) = state else { return false }

        switch error {
        case .noConnection, .tooManyRequests, .serviceUnavailable:
            return true
        case .unauthorized:
            // The key is rejected, and will be again.
            return false
        }
    }

    /// Repeats the failed search at once, without debounce.
    func retry() {
        guard canRetry, let query = SearchQuery(searchText) else { return }

        startSearch(for: query, debounced: false)
    }
}

// MARK: - Opening a country

extension SearchViewModel {
    /// The view model of the detail of `country`, one of the results.
    func detailViewModel(for country: Country) -> CountryDetailViewModel {
        CountryDetailViewModel(country: country, flagImageRepository: flagImageRepository)
    }
}

// MARK: - Searching

private extension SearchViewModel {
    func searchTextDidChange(from oldText: String) {
        let query = SearchQuery(searchText)

        // Same query (trailing space, other capitalization): nothing restarts.
        guard query != SearchQuery(oldText) else { return }

        if let query {
            startSearch(for: query, debounced: true)
        } else {
            // Too short to search: cancel whatever was on its way.
            searchTask?.cancel()
            searchTask = nil
            state = .idle
        }
    }

    /// Starts the search for `query`, replacing the one in progress.
    ///
    /// - Parameter debounced: Whether to wait for the user to stop typing first.
    func startSearch(for query: SearchQuery, debounced: Bool) {
        searchTask?.cancel()

        // The old results belong to another search: they leave now.
        state = .loading

        // Weak self: the view model owns the task, not the other way round.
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

            // A replaced search shows nothing, however it ended: cancelling
            // cannot stop a repository that ignores it, or a result already on
            // its way back. Results and errors both pass this one check, which
            // runs on the main actor like `cancel()`, so nothing can replace
            // the search between the check and the assignment.
            guard !Task.isCancelled else { return }
            self?.state = outcome
        }
    }
}
