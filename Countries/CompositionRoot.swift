import CountriesData
import CountriesDomain
import CountriesPresentation

/// What the app shows when it starts.
enum RootScreen {
    /// The search screen, with its view model. The app keeps the view model
    /// for as long as it runs, and with it the one network session and the
    /// one cache behind it.
    case search(SearchViewModel)

    /// How to give the app an API key, because it was built without one.
    case missingAPIKey
}

/// The composition root: the one place that knows the three layers of the app
/// and puts them together.
///
/// The layers only know abstractions of each other. Which implementation
/// stands behind each of them is decided here, once, when the app starts:
/// nothing below creates its own collaborators.
///
/// Building the graph sends nothing to the network. The first request is the
/// first search of the user.
@MainActor
enum CompositionRoot {
    /// Decides what the app shows when it starts, and builds what that screen
    /// needs.
    ///
    /// Both parameters are what the process finds when it starts. The app
    /// passes the real ones, and tests whatever they want to try.
    ///
    /// - Parameters:
    ///   - configuration: The configuration of the app, or the reason it has
    ///     none.
    ///   - launchArguments: The arguments the app was launched with.
    static func makeRootScreen(
        configuration: Result<AppConfiguration, AppConfiguration.LoadingError>,
        launchArguments: [String]
    ) -> RootScreen {
        #if DEBUG
        // The UI tests ask for countries that are always the same, and that
        // need neither the network nor an API key.
        if launchArguments.contains(UITestCountryRepository.launchArgument) {
            return .search(makeSearchViewModel(repository: UITestCountryRepository()))
        }
        #endif

        // The switch has no `default`, so a new reason not to have a
        // configuration does not compile until the app has a screen for it.
        switch configuration {
        case let .success(configuration):
            return .search(makeSearchViewModel(repository: makeCountryRepository(apiKey: configuration.apiKey)))
        case .failure(.missingAPIKey):
            return .missingAPIKey
        }
    }

    /// The data layer: the session, the network client on top of it and the
    /// repository on top of both, which owns the cache. There is one of each
    /// for the whole app.
    private static func makeCountryRepository(apiKey: APIKey) -> any CountryRepository {
        let sessionManager = SessionManager(baseURL: .restCountriesAPI, apiKey: apiKey)
        let networkClient = DefaultNetworkClient(sessionManager: sessionManager)
        return DefaultCountryRepository(networkClient: networkClient)
    }

    /// The domain and the presentation of the search, on top of whichever
    /// repository finds the countries.
    private static func makeSearchViewModel(repository: any CountryRepository) -> SearchViewModel {
        SearchViewModel(searchCountries: SearchCountriesUseCase(repository: repository))
    }
}
