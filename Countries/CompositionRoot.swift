import CountriesData
import CountriesDomain
import CountriesPresentation

/// What the app shows when it starts.
enum RootScreen {
    /// The search screen, with its view model. The app keeps the view model
    /// for as long as it runs, and with it the one network session and the
    /// caches behind it.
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
        // The UI tests ask for countries and flags that are always the same,
        // and that need neither the network nor an API key.
        if launchArguments.contains(UITestCountryRepository.launchArgument) {
            let repository = UITestCountryRepository()
            return .search(makeSearchViewModel(countryRepository: repository, flagImageRepository: repository))
        }
        #endif

        // The switch has no `default`, so a new reason not to have a
        // configuration does not compile until the app has a screen for it.
        switch configuration {
        case let .success(configuration):
            // The data layer: one network client, and on top of it a
            // repository for each thing the app asks for, with a cache of its
            // own.
            return RootScreen.search(makeSearchViewModel(apiKey: configuration.apiKey))
        case .failure(.missingAPIKey):
            return .missingAPIKey
        }
    }

    /// The network of the app: the session and the client on top of it. There
    /// is one of each for the whole app, and every repository shares them.
    private static func makeNetworkClient(apiKey: APIKey) -> any NetworkClient {
        let sessionManager = SessionManager(baseURL: .restCountriesAPI, apiKey: apiKey)
        return DefaultNetworkClient(sessionManager: sessionManager)
    }

    /// The domain and the presentation of the search, on top of whichever
    /// repositories find the countries and the images of their flags.
    private static func makeSearchViewModel(apiKey: APIKey) -> SearchViewModel {
        let networkClient = makeNetworkClient(apiKey: apiKey)
        let countryRepository = DefaultCountryRepository(networkClient: networkClient)
        let flagImageRepository = DefaultFlagImageRepository(networkClient: networkClient)
        return SearchViewModel(
            searchCountries: SearchCountriesUseCase(repository: countryRepository),
            flagImageRepository: flagImageRepository
        )
    }

    /// The domain and the presentation of the search, on top of whichever
    /// repositories find the countries and the images of their flags.
    private static func makeSearchViewModel(
        countryRepository: any CountryRepository,
        flagImageRepository: any FlagImageRepository
    ) -> SearchViewModel {
        SearchViewModel(
            searchCountries: SearchCountriesUseCase(repository: countryRepository),
            flagImageRepository: flagImageRepository
        )
    }
}
