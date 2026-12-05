#if DEBUG
import CountriesDomain

/// The repository the UI tests run the app with, in place of the one that
/// calls the API. It answers every search with the same countries.
///
/// A UI test has to find the same countries on every run and on every machine,
/// including one without an API key, and it must not spend the monthly quota
/// of the key. Replacing the source of the countries is what the repository
/// protocol of the domain is for: everything above it runs as it is.
///
/// It cannot end up answering the searches of a user. It only exists in debug
/// builds, and the app only uses it when it is launched with
/// ``launchArgument``, which nothing but the UI tests passes.
struct UITestCountryRepository: CountryRepository {
    /// The launch argument that makes the app search here instead of in the
    /// API.
    static let launchArgument = "--ui-test-countries"

    func countries(matching query: SearchQuery) -> [Country] {
        Self.countries
    }

    /// Three of the countries the API finds for "united", with the data it
    /// gave for them.
    private static let countries = [
        Country(
            id: "8005108b-5dba-49c6-b4a5-3c774d8c40d4",
            name: "United Arab Emirates",
            officialName: "United Arab Emirates",
            flagEmoji: "🇦🇪",
            capitals: ["Abu Dhabi"],
            region: "Asia",
            subregion: "Western Asia",
            population: 11_027_129,
            languages: ["Arabic"]
        ),
        Country(
            id: "04f856df-5827-486d-a5a9-9788eb95bd44",
            name: "United Kingdom",
            officialName: "United Kingdom of Great Britain and Northern Ireland",
            flagEmoji: "🇬🇧",
            capitals: ["London"],
            region: "Europe",
            subregion: "Northern Europe",
            population: 66_912_637,
            languages: ["English"]
        ),
        Country(
            id: "467fe370-98e1-4de6-acef-4daa4db4b765",
            name: "United States",
            officialName: "United States of America",
            flagEmoji: "🇺🇸",
            capitals: ["Washington, D.C."],
            region: "Americas",
            subregion: "North America",
            population: 341_784_857,
            languages: ["English"]
        ),
    ]
}
#endif
