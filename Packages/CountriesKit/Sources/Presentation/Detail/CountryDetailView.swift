import SwiftUI

/// The detail screen: the country the user selected, with what is known about
/// it.
///
/// The view decides nothing. Which facts there are, how each one is written
/// and what stands for the flag comes from the view model; the view lays them
/// out and gives each title its words.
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
        // The image is asked for when the screen appears. The task belongs to
        // the view: leaving the screen cancels it, and with it a download
        // that nobody is waiting for.
        .task {
            await viewModel.loadFlagImage()
        }
    }

    private var header: some View {
        VStack(spacing: 8) {
            flag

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
