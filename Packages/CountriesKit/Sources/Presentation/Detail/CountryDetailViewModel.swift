import CountriesDomain
import Foundation
import Observation
import UIKit

/// What the detail screen says about a country: which facts there are to show,
/// how each of them is written and what stands where its flag goes.
///
/// A country only guarantees its name. The screen shows what the country has
/// and leaves out the rest: where a fact is missing it shows nothing, instead
/// of "unknown" or "none". The app cannot tell those two apart, so it claims
/// neither.
///
/// The facts are those of the country the list already had. They do not change
/// while the country is on screen, so they are worked out once, in `init`. The
/// image of the flag is the one thing that arrives later, and therefore the
/// only state there is to observe.
///
/// The rules live here, and not in the view, so that tests can check them
/// without drawing anything.
@MainActor
@Observable
final class CountryDetailViewModel {
    /// A fact about the country, already written out, under its title.
    struct Field: Equatable, Identifiable {
        /// What a field is about. The view turns it into words, so tests
        /// compare values and not wording.
        ///
        /// The singular and the plural are different titles. Which of them a
        /// field takes depends on the country, and so it is decided here.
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

        /// The image of the flag.
        case image(UIImage)

        /// The flag as an emoji. It takes the place of an image that cannot
        /// be shown: a country brings its emoji with it, so there is nothing
        /// to wait for and nothing that can fail.
        case emoji(String)

        /// Nothing: the country has no flag the app can show.
        case missing
    }

    /// The name the country is commonly known by.
    let name: String

    /// The formal name, or `nil` when it adds nothing to ``name``.
    let officialName: String?

    /// The part of the world the country belongs to, such as "Europe", or
    /// `nil` when it is not known.
    ///
    /// The region and the ``subregion`` say where the country is, and need no
    /// title to say it. That is why they are not among ``fields``: the screen
    /// shows them on their own, next to the names.
    let region: String?

    /// A finer division of ``region``, such as "Southern Europe", or `nil`
    /// when it is not known.
    let subregion: String?

    /// The facts the country has that go under a title, in the order the
    /// screen shows them. It is empty for a country that has none of them.
    let fields: [Field]

    /// What the screen shows where the flag goes. It starts as ``Flag/loading``
    /// when the country has an image, and stays so until ``loadFlagImage()``
    /// finds out whether it can be shown.
    private(set) var flag: Flag

    /// What stands for the flag when its image cannot be shown.
    private let flagWithoutImage: Flag

    private let flagImageURL: URL?
    private let flagImageRepository: any FlagImageRepository

    /// - Parameters:
    ///   - country: The country to show.
    ///   - flagImageRepository: Where the image of the flag comes from.
    ///   - locale: The conventions numbers are written with. By default, those
    ///     of the device. The app is only in English, but how a number is
    ///     grouped depends on the region of the user and not on the language:
    ///     where the comma is the decimal separator, as in Spain, "87,146"
    ///     reads as eighty-seven and a fraction. Tests pass a fixed locale, so
    ///     that they do not depend on the device they run on.
    init(country: Country, flagImageRepository: any FlagImageRepository, locale: Locale = .current) {
        name = country.name

        // Many countries are formally called what everybody calls them. Saying
        // the same name twice would add nothing.
        officialName = country.officialName == country.name ? nil : country.officialName

        region = country.region
        subregion = country.subregion

        fields = [
            Field(listing: country.capitals, singular: .capital, plural: .capitals),
            // Zero is a population like any other: that of a territory where
            // nobody lives. Only a population that is not known is left out.
            country.population.map { Field(title: .population, value: $0.formatted(.number.locale(locale))) },
            Field(listing: country.languages, singular: .language, plural: .languages),
        ].compactMap { $0 }

        let flagWithoutImage = country.flagEmoji.map(Flag.emoji) ?? .missing
        self.flagWithoutImage = flagWithoutImage
        self.flagImageRepository = flagImageRepository
        flagImageURL = country.flagImageURL

        // Creating the view model asks for nothing. A country without an image
        // shows from the start what it will end up showing.
        flag = country.flagImageURL == nil ? flagWithoutImage : .loading
    }

    /// Gets the image of the flag, unless the country has none or the screen
    /// already knows what to show. The screen calls it when it appears.
    ///
    /// The repository answers with a file. Turning it into an image happens
    /// here, because what counts as one is a matter of what the screen can
    /// draw: a file that is not an image is one more way of not having it.
    func loadFlagImage() async {
        guard flag == .loading, let flagImageURL else { return }

        do {
            let file = try await flagImageRepository.flagImage(at: flagImageURL)
            flag = UIImage(data: file).map(Flag.image) ?? flagWithoutImage
        } catch is CancellationError {
            // The screen went away while the image was on its way. Nothing
            // has failed, so the flag stays as it is: a screen that came back
            // would ask again.
        } catch {
            flag = flagWithoutImage
        }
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
