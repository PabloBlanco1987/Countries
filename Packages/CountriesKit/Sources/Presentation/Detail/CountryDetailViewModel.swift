import CountriesDomain
import Foundation

/// What the detail screen says about a country: which facts there are to show
/// and how each of them is written.
///
/// A country only guarantees its name. The screen shows what the country has
/// and leaves out the rest: a fact that is missing gets no line, instead of one
/// that says "unknown" or "none". The app cannot tell those two apart, so it
/// claims neither.
///
/// It is a value, and not an observable object like the view model of the
/// search. A country does not change while it is on screen, so there is no
/// state to observe and nothing to wait for. What there is are rules, and they
/// live here, and not in the view, so that tests can check them without
/// drawing anything.
struct CountryDetailViewModel {
    /// A line of the screen: a fact about the country, already written out.
    struct Field: Equatable, Identifiable {
        /// What a field is about. The view turns it into words, so tests
        /// compare values and not wording.
        ///
        /// The singular and the plural are different titles. Which of them a
        /// field takes depends on the country, and so it is decided here.
        enum Title {
            case capital
            case capitals
            case region
            case subregion
            case population
            case language
            case languages
        }

        let title: Title
        let value: String

        /// A country has at most one field of each title.
        var id: Title { title }
    }

    /// The flag as an emoji, or `nil` when the country has none.
    let flag: String?

    /// The name the country is commonly known by.
    let name: String

    /// The formal name, or `nil` when it adds nothing to ``name``.
    let officialName: String?

    /// The facts the country has, in the order the screen shows them. It is
    /// empty for a country that is nothing but its name.
    let fields: [Field]

    /// - Parameters:
    ///   - country: The country to show.
    ///   - locale: The conventions numbers are written with. By default, those
    ///     of the device. The app is only in English, but how a number is
    ///     grouped depends on the region of the user and not on the language:
    ///     where the comma is the decimal separator, as in Spain, "87,146"
    ///     reads as eighty-seven and a fraction. Tests pass a fixed locale, so
    ///     that they do not depend on the device they run on.
    init(country: Country, locale: Locale = .current) {
        flag = country.flagEmoji
        name = country.name

        // Many countries are formally called what everybody calls them. Saying
        // the same name twice would add nothing.
        officialName = country.officialName == country.name ? nil : country.officialName

        fields = [
            Field(listing: country.capitals, singular: .capital, plural: .capitals),
            country.region.map { Field(title: .region, value: $0) },
            country.subregion.map { Field(title: .subregion, value: $0) },
            // Zero is a population like any other: that of a territory where
            // nobody lives. Only a population that is not known is left out.
            country.population.map { Field(title: .population, value: $0.formatted(.number.locale(locale))) },
            Field(listing: country.languages, singular: .language, plural: .languages),
        ].compactMap { $0 }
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
