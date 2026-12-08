import CountriesDomain
import Foundation
import ImageIO
import Observation

/// What the detail screen says about a country: which facts to show, how each
/// is written and what stands where the flag goes.
///
/// Only the name is guaranteed, so a missing fact is left out rather than shown
/// as "unknown". Facts are computed once in `init`; the flag image is the only
/// observed state. The rules live here, not in the view, so tests need no UI.
@MainActor
@Observable
final class CountryDetailViewModel {
    /// A fact about the country, already written out, under its title.
    struct Field: Equatable, Identifiable {
        /// What a field is about. The view turns it into words. Singular and
        /// plural are different titles, chosen here.
        enum Title {
            case capital
            case capitals
            case population
            case language
            case languages
        }

        let title: Title
        let value: String

        /// A country has at most one field of each title.
        var id: Title { title }
    }

    /// What the screen shows where the flag goes.
    enum Flag: Equatable {
        /// The image of the flag is on its way.
        case loading

        /// The image of the flag. SwiftUI draws a `CGImage` directly, so the
        /// flag never goes through a `UIImage`.
        case image(CGImage)

        /// The flag as an emoji, in place of an image that cannot be shown.
        case emoji(String)

        /// Nothing: the country has no flag the app can show.
        case missing
    }

    /// The name the country is commonly known by.
    let name: String

    /// The formal name, or `nil` when it adds nothing to ``name``.
    let officialName: String?

    /// The part of the world, such as "Europe", or `nil`. Not among ``fields``:
    /// the screen shows region and ``subregion`` next to the names.
    let region: String?

    /// A finer division of ``region``, such as "Southern Europe", or `nil`
    /// when it is not known.
    let subregion: String?

    /// The facts the country has that go under a title, in the order the
    /// screen shows them. It is empty for a country that has none of them.
    let fields: [Field]

    /// What the screen shows where the flag goes: ``Flag/loading`` until
    /// ``loadFlagImage()`` finds out whether the image can be shown.
    private(set) var flag: Flag

    /// What stands for the flag when its image cannot be shown.
    private let flagWithoutImage: Flag

    private let flagImageURL: URL?
    private let flagImageRepository: any FlagImageRepository

    /// - Parameter locale: How numbers are written; the device's by default.
    ///   Tests pass a fixed one.
    init(country: Country, flagImageRepository: any FlagImageRepository, locale: Locale = .current) {
        name = country.name

        // Don't repeat the name when it is also the official one.
        officialName = country.officialName == country.name ? nil : country.officialName

        region = country.region
        subregion = country.subregion

        fields = [
            Field(listing: country.capitals, singular: .capital, plural: .capitals),
            // Zero is a valid population; only an unknown one is left out.
            country.population.map { Field(title: .population, value: $0.formatted(.number.locale(locale))) },
            Field(listing: country.languages, singular: .language, plural: .languages),
        ].compactMap { $0 }

        let flagWithoutImage = country.flagEmoji.map(Flag.emoji) ?? .missing
        self.flagWithoutImage = flagWithoutImage
        self.flagImageRepository = flagImageRepository
        flagImageURL = country.flagImageURL

        // No image to wait for: show the final flag from the start.
        flag = country.flagImageURL == nil ? flagWithoutImage : .loading
    }

    /// Gets the flag image, unless there is none or it is already resolved.
    /// Called when the screen appears. A file that is not an image counts as
    /// having none.
    func loadFlagImage() async {
        guard flag == .loading, let flagImageURL else { return }

        do {
            let file = try await flagImageRepository.flagImage(at: flagImageURL)
            flag = Self.decodedImage(from: file).map(Flag.image) ?? flagWithoutImage
        } catch is CancellationError {
            // Not a failure: stay `.loading` so a returning screen asks again.
        } catch {
            flag = flagWithoutImage
        }
    }
}

private extension CountryDetailViewModel {
    /// The image that `file` holds, or `nil` when it is not an image.
    static func decodedImage(from file: Data) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(file as CFData, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }
}

private extension CountryDetailViewModel.Field {
    /// A field that lists `values`, separated by commas, under the title that
    /// fits how many there are. `nil` when there is nothing to list.
    init?(listing values: [String], singular: Title, plural: Title) {
        guard !values.isEmpty else { return nil }

        self.init(
            title: values.count == 1 ? singular : plural,
            value: values.joined(separator: ", ")
        )
    }
}
