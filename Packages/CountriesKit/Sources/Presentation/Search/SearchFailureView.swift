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
                title: Text("search_noConnectionTitle", bundle: .module),
                description: Text("search_noConnectionDescription", bundle: .module)
            )
        case .tooManyRequests:
            failure(
                symbol: "hourglass",
                title: Text("search_tooManyRequestsTitle", bundle: .module),
                description: Text("search_tooManyRequestsDescription", bundle: .module)
            )
        case .unauthorized:
            failure(
                symbol: "key.slash",
                title: Text("search_unauthorizedTitle", bundle: .module),
                description: Text("search_unauthorizedDescription", bundle: .module)
            )
        case .serviceUnavailable:
            failure(
                symbol: "exclamationmark.triangle",
                title: Text("search_serviceUnavailableTitle", bundle: .module),
                description: Text("search_serviceUnavailableDescription", bundle: .module)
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
        .placedNearTop()

        if let retry {
            // The button sits at the bottom of the screen, and not below the
            // description as one of the actions of the view above: it stays
            // in the same place whatever the message says, within reach of
            // the thumb.
            message.safeAreaInset(edge: .bottom) {
                Button(action: retry) {
                    Text("search_tryAgainButton", bundle: .module)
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
