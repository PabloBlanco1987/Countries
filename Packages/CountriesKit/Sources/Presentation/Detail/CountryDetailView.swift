import SwiftUI

/// The detail screen: the country the user selected, with what is known about
/// it.
///
/// The view decides nothing. Which facts there are and how each one is written
/// comes from the view model; the view lays them out and gives each title its
/// words.
///
/// The country is the one the list already had, so the screen has nothing to
/// load, and therefore nothing to wait for and nothing that can fail.
struct CountryDetailView: View {
    let viewModel: CountryDetailViewModel

    var body: some View {
        List {
            Section {
                header
            }

            Section {
                if viewModel.fields.isEmpty {
                    Text("No more details are available for this country.", bundle: .module)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(viewModel.fields) { field in
                        LabeledContent {
                            Text(field.value)
                        } label: {
                            title(of: field)
                        }
                    }
                }
            }
        }
        // The name is in the header, where a long one has room to wrap. The
        // bar keeps no title, and no space for a large one.
        .navigationBarTitleDisplayMode(.inline)
    }

    private var header: some View {
        VStack(spacing: 8) {
            if let flag = viewModel.flag {
                Text(flag)
                    .font(.system(size: 80))
            }

            Text(viewModel.name)
                .font(.title2.bold())

            if let officialName = viewModel.officialName {
                Text(officialName)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .listRowBackground(Color.clear)
    }

    /// The words for the title of `field`.
    ///
    /// The switch has no `default`, so a new title does not compile until it
    /// has words, and each of them is a key of the String Catalog.
    private func title(of field: CountryDetailViewModel.Field) -> Text {
        switch field.title {
        case .capital:
            Text("Capital", bundle: .module)
        case .capitals:
            Text("Capitals", bundle: .module)
        case .region:
            Text("Region", bundle: .module)
        case .subregion:
            Text("Subregion", bundle: .module)
        case .population:
            Text("Population", bundle: .module)
        case .language:
            Text("Language", bundle: .module)
        case .languages:
            Text("Languages", bundle: .module)
        }
    }
}
