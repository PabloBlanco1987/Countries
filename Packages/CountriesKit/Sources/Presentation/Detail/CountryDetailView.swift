import SwiftUI

/// The detail screen: the country the user selected, with what is known about
/// it.
///
/// The view decides nothing. Which facts there are, how each one is written
/// and what stands for the flag comes from the view model; the view lays them
/// out, gives each title its words and its symbol, and shows the region and
/// the subregion as tags under the name.
///
/// The facts are those of the country the list already had, so they are on
/// screen from the first moment. Only the image of the flag has to be waited
/// for, and the screen is complete without it.
struct CountryDetailView: View {
    /// The view keeps the first view model it is given, as state of its own.
    ///
    /// SwiftUI is free to create this view again, and the search screen would
    /// give it a new view model each time. Without the state, the image that
    /// had been loaded would go with the view model that held it.
    @State private var viewModel: CountryDetailViewModel

    init(viewModel: CountryDetailViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                header

                if viewModel.fields.isEmpty {
                    Text("detail_noDetailsMessage", bundle: .module)
                        .foregroundStyle(.secondary)
                } else {
                    factGrid
                }
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
        // The name is in the header, where a long one has room to wrap. The
        // bar keeps no title, and no space for a large one.
        .navigationBarTitleDisplayMode(.inline)
        // The image is asked for when the screen appears. The task belongs to
        // the view: leaving the screen cancels it, and with it a download
        // that nobody is waiting for.
        .task {
            await viewModel.loadFlagImage()
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(spacing: 16) {
            flag

            VStack(spacing: 4) {
                Text(viewModel.name)
                    .font(.title.bold())

                if let officialName = viewModel.officialName {
                    Text(officialName)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .multilineTextAlignment(.center)

            if viewModel.region != nil || viewModel.subregion != nil {
                // Side by side when they fit, one below the other when they
                // do not, as the long names of some subregions need.
                ViewThatFits {
                    HStack(spacing: 8) { tags }
                    VStack(spacing: 8) { tags }
                }
            }
        }
    }

    /// The height of the flag. It is that of the emoji, so the name below
    /// stays where it is whichever of them the screen ends up showing.
    private static let flagHeight: CGFloat = 96

    @ViewBuilder
    private var flag: some View {
        switch viewModel.flag {
        case .loading:
            ProgressView()
                .frame(height: Self.flagHeight)
        case let .image(image):
            // Flags come in many proportions, so the image keeps its own and
            // only its height is fixed.
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .clipShape(.rect(cornerRadius: 6))
                // A faint rim around the flag. Without it, a flag with a black
                // or a white edge melts into the background of the screen. It
                // is a shadow and not a border because a shadow follows the
                // shape of the image, and not every flag is a rectangle.
                .shadow(color: .secondary, radius: 1)
                .frame(height: Self.flagHeight)
        case let .emoji(emoji):
            Text(emoji)
                .font(.system(size: 80))
                .frame(height: Self.flagHeight)
        case .missing:
            EmptyView()
        }
    }

    // MARK: - Tags

    /// Where the country is, as tags: its region and its subregion, the ones
    /// it has.
    @ViewBuilder
    private var tags: some View {
        if let region = viewModel.region {
            tag(region)
        }

        if let subregion = viewModel.subregion {
            tag(subregion)
        }
    }

    private func tag(_ text: String) -> some View {
        Text(text)
            .font(.footnote.weight(.medium))
            .foregroundStyle(.tint)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(.tint.opacity(0.12), in: .capsule)
    }

    // MARK: - Facts

    /// The facts in cards, two to a row, in the order of the view model. When
    /// there is an odd number of them, the last one takes the whole row.
    private var factGrid: some View {
        let facts = viewModel.fields

        return Grid(horizontalSpacing: 12, verticalSpacing: 12) {
            ForEach(Array(stride(from: 0, to: facts.count, by: 2)), id: \.self) { index in
                GridRow {
                    if index + 1 < facts.count {
                        card(for: facts[index])
                        card(for: facts[index + 1])
                    } else {
                        card(for: facts[index])
                            .gridCellColumns(2)
                    }
                }
            }
        }
    }

    private func card(for field: CountryDetailViewModel.Field) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Label {
                title(of: field)
            } icon: {
                Image(systemName: symbol(of: field))
            }
            .font(.caption.weight(.medium))
            .foregroundStyle(.tint)

            Text(field.value)
                .font(.body.weight(.semibold))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(12)
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 14))
    }

    /// The symbol that goes with the title of `field`.
    private func symbol(of field: CountryDetailViewModel.Field) -> String {
        switch field.title {
        case .capital, .capitals:
            "building.columns"
        case .population:
            "person.3"
        case .language, .languages:
            "character.bubble"
        }
    }

    /// The words for the title of `field`.
    ///
    /// The switch has no `default`, so a new title does not compile until it
    /// has words, and each of them is a key of the String Catalog.
    private func title(of field: CountryDetailViewModel.Field) -> Text {
        switch field.title {
        case .capital:
            Text("detail_capitalTitle", bundle: .module)
        case .capitals:
            Text("detail_capitalsTitle", bundle: .module)
        case .population:
            Text("detail_populationTitle", bundle: .module)
        case .language:
            Text("detail_languageTitle", bundle: .module)
        case .languages:
            Text("detail_languagesTitle", bundle: .module)
        }
    }
}
