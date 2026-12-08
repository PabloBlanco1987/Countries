#if DEBUG
import CountriesDomain
import UIKit

/// The repository the UI tests run the app with, in place of the ones that go
/// to the network. It answers every search with the same countries, and every
/// request for the image of a flag with the same image.
///
/// A UI test has to find the same countries on every run and on every machine,
/// including one without an API key or without a connection, and it must not
/// spend the monthly quota of the key. Replacing the source of the data is
/// what the repository protocols of the domain are for: everything above them
/// runs as it is.
///
/// It cannot end up answering a user. It only exists in debug builds, and the
/// app only uses it when it is launched with ``launchArgument``, which nothing
/// but the UI tests passes.
struct UITestCountryRepository: CountryRepository, FlagImageRepository {
    /// The launch argument that makes the app ask here instead of the network.
    static let launchArgument = "--ui-test-countries"

    func countries(matching query: SearchQuery) -> [Country] {
        Self.countries
    }

    /// A plain rectangle with the proportions of a flag, whichever the flag
    /// that is asked for. It is drawn here rather than stored in the app: the
    /// screen only needs a file it can read as an image.
    func flagImage(at url: URL) -> Data {
        let size = CGSize(width: 3, height: 2)

        return UIGraphicsImageRenderer(size: size).pngData { context in
            UIColor.systemTeal.setFill()
            context.fill(CGRect(origin: .zero, size: size))
        }
    }

    /// Three of the countries the API finds for "united", with the data it
    /// gave for them.
    private static let countries = [
        Country(
            id: "8005108b-5dba-49c6-b4a5-3c774d8c40d4",
            name: "United Arab Emirates",
            officialName: "United Arab Emirates",
            flagEmoji: "🇦🇪",
            flagImageURL: URL(string: "https://flags.restcountries.com/v5/w640/ae.png"),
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
            flagImageURL: URL(string: "https://flags.restcountries.com/v5/w640/gb.png"),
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
            flagImageURL: URL(string: "https://flags.restcountries.com/v5/w640/us.png"),
            capitals: ["Washington, D.C."],
            region: "Americas",
            subregion: "North America",
            population: 341_784_857,
            languages: ["English"]
        ),
    ]
}
#endif
