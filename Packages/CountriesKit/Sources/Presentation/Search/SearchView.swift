import CountriesDomain
import SwiftUI

/// The search screen: a search field and, below it, what the search for its
/// text has to show.
///
/// The view decides nothing. It binds the field to the view model, which
/// reacts to the text by itself, and draws the state it finds there.
///
/// It creates neither its view model nor the navigation stack it lives in:
/// whoever puts the screen on display owns both. SwiftUI creates a view again
/// and again, and a search in progress should not depend on that.
///
/// Selecting a country opens its detail. A row is a link that carries the
/// country, and what a country leads to is declared here too, next to the
/// link: one is of no use without the other. The detail gets the country the
/// list already has, so opening it asks for nothing but the image of its flag.
///
/// The texts are looked up in the String Catalog of this module, hence
/// `bundle: .module`. Without it, SwiftUI would look for them in the app.
public struct SearchView: View {
    @Bindable private var viewModel: SearchViewModel

    public init(viewModel: SearchViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            // The background of a grouped list, behind every state, so the
            // screen keeps its color when the results come and go.
            .background(Color(.systemGroupedBackground))
            .navigationTitle(Text("search_title", bundle: .module))
            // The field stays at the top, under the title, and is always on
            // display. Without a placement, iOS 26 and later put it at the
            // bottom of the screen.
            .searchable(text: $viewModel.searchText, placement: .navigationBarDrawer(displayMode: .always))
            // The names of countries are proper nouns, and the user may type
            // them in any language. The keyboard would "correct" them into
            // other words, and the app would search for those instead.
            .autocorrectionDisabled()
            .navigationDestination(for: Country.self) { country in
                CountryDetailView(viewModel: viewModel.detailViewModel(for: country))
            }
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.state {
        case .idle:
            ContentUnavailableView {
                Label {
                    Text("search_idleTitle", bundle: .module)
                } icon: {
                    Image(systemName: "globe")
                }
            } description: {
                Text("search_idleDescription \(SearchQuery.minimumLength)", bundle: .module)
            }
            .placedNearTop()
        case .loading:
            ProgressView()
        case let .loaded(countries):
            List(countries) { country in
                NavigationLink(value: country) {
                    CountryRow(country: country)
                }
            }
            .listStyle(.insetGrouped)
        case .empty:
            // The view of the system for a search without results. It names
            // the text that found nothing by itself.
            ContentUnavailableView.search
                .placedNearTop()
        case let .failed(error):
            SearchFailureView(error: error, retry: viewModel.canRetry ? viewModel.retry : nil)
        }
    }
}
