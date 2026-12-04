import CountriesDomain
import SwiftUI

/// What the search screen shows when a search fails: what happened, in terms
/// the user can act on, and a way to try again when trying again can help.
///
/// Turning an error into words is the job of a view, not of the view model.
/// The view model says what happened with a value of the domain, which tests
/// compare without depending on any wording.
///
/// The switch has no `default`, so a new case of ``CountrySearchError`` does
/// not compile until someone decides what the screen says about it.
struct SearchFailureView: View {
    let error: CountrySearchError

    /// Searches again, or `nil` when searching again cannot fix the failure.
    ///
    /// It runs on the main actor, as the view model it calls and the action of
    /// the button that calls it do.
    let retry: (@MainActor () -> Void)?

    var body: some View {
        switch error {
        case .noConnection:
            failure(
                symbol: "wifi.slash",
                title: Text("No Connection", bundle: .module),
                description: Text("Check your internet connection and try again.", bundle: .module)
            )
        case .tooManyRequests:
            failure(
                symbol: "hourglass",
                title: Text("Too Many Searches", bundle: .module),
                description: Text("The service is receiving more searches than it accepts. Wait a few seconds and try again.", bundle: .module)
            )
        case .unauthorized:
            failure(
                symbol: "key.slash",
                title: Text("API Key Not Accepted", bundle: .module),
                description: Text("The service rejected the API key of the app. Searching again will not help: the key has to be replaced.", bundle: .module)
            )
        case .serviceUnavailable:
            failure(
                symbol: "exclamationmark.triangle",
                title: Text("Service Unavailable", bundle: .module),
                description: Text("The service is not answering as expected. Try again in a moment.", bundle: .module)
            )
        }
    }

    @ViewBuilder
    private func failure(symbol: String, title: Text, description: Text) -> some View {
        let message = ContentUnavailableView {
            Label {
                title
            } icon: {
                Image(systemName: symbol)
            }
        } description: {
            description
        }

        if let retry {
            // The button sits at the bottom of the screen, and not below the
            // description as one of the actions of the view above. On iOS
            // 27.2, once the search field is cleared with its button and the
            // keyboard dismissed, touches no longer arrive at a band in the
            // middle of the screen, where the field was while the keyboard was
            // up, and a button there stops answering. Measured on the
            // simulator of Xcode 27.2; iOS 18.6 and 26.5 do not do it.
            message.safeAreaInset(edge: .bottom) {
                Button(action: retry) {
                    Text("Try Again", bundle: .module)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .padding()
            }
        } else {
            message
        }
    }
}
