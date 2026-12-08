import CountriesPresentation
import SwiftUI

@main
struct CountriesApp: App {
    /// What the app shows, decided once, when it starts.
    ///
    /// It is state of the app, and not something `body` creates, so that
    /// SwiftUI keeps it however many times it evaluates `body`. The view model
    /// of the search lives as long as the app does, and so do a search in
    /// progress and the results on screen.
    @State private var rootScreen = CompositionRoot.makeRootScreen(
        configuration: Result { () throws(AppConfiguration.LoadingError) in
            try AppConfiguration.load() },
        launchArguments: ProcessInfo.processInfo.arguments
    )

    var body: some Scene {
        WindowGroup {
            switch rootScreen {
            case let .search(viewModel):
                // The stack belongs to the app. The search screen declares
                // where its countries lead to, and knows nothing about what it
                // is shown in.
                NavigationStack {
                    SearchView(viewModel: viewModel)
                }
            case .missingAPIKey:
                MissingAPIKeyView()
            }
        }
    }
}
