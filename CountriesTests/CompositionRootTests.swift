import Testing
@testable import Countries

/// What the app shows when it starts, for each thing it can find then. Nothing
/// here draws a screen or touches the network: building the search sends no
/// request.
@Suite("CompositionRoot")
@MainActor
struct CompositionRootTests {
    @Test("Shows the search when the app has an API key")
    func showsTheSearchWithAnAPIKey() throws {
        let configuration = try AppConfiguration(infoDictionary: [AppConfiguration.apiKeyInfoKey: "rc_test_123"])

        let rootScreen = CompositionRoot.makeRootScreen(configuration: .success(configuration), launchArguments: [])

        #expect(rootScreen.isSearch)
    }

    @Test("Shows how to add the API key when the app has none, and does not build the search")
    func showsHowToAddTheAPIKeyWithoutOne() {
        let rootScreen = CompositionRoot.makeRootScreen(configuration: .failure(.missingAPIKey), launchArguments: [])

        #expect(rootScreen.isMissingAPIKey)
    }

    #if DEBUG
    @Test("Launched by the UI tests, shows the search even without an API key: its countries do not come from the API")
    func showsTheSearchForTheUITestsWithoutAnAPIKey() {
        let rootScreen = CompositionRoot.makeRootScreen(
            configuration: .failure(.missingAPIKey),
            launchArguments: ["Countries", UITestCountryRepository.launchArgument]
        )

        #expect(rootScreen.isSearch)
    }

    @Test("Only the launch argument of the UI tests replaces the API: any other argument changes nothing")
    func ignoresOtherLaunchArguments() {
        let rootScreen = CompositionRoot.makeRootScreen(
            configuration: .failure(.missingAPIKey),
            launchArguments: ["Countries", "--ui-test", "-AppleLanguages", "(en)"]
        )

        #expect(rootScreen.isMissingAPIKey)
    }
    #endif
}

private extension RootScreen {
    var isSearch: Bool {
        if case .search = self { true } else { false }
    }

    var isMissingAPIKey: Bool {
        if case .missingAPIKey = self { true } else { false }
    }
}
