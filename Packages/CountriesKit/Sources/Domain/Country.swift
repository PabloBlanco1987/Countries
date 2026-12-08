import Foundation

/// A country, as the search results and the detail screen need it.
///
/// Only ``id`` and ``name`` are guaranteed. The source of the data promises no
/// other field, so everything else is optional or an empty collection, and a
/// country is never lost because a secondary detail is missing.
///
/// The type models what the app shows, not how an API spells it: translating one
/// into the other is the data layer's job.
///
/// ``id`` gives a country its identity in lists and navigation. Equality compares
/// every field, so a view can tell when the data of a country has changed.
public struct Country: Identifiable, Hashable, Sendable {
    /// A stable identifier, unique among countries.
    public let id: String

    /// The name the country is commonly known by, such as "Spain".
    public let name: String

    /// The formal name, such as "Kingdom of Spain".
    public let officialName: String?

    /// The flag as an emoji, such as "🇪🇸".
    public let flagEmoji: String?

    /// Where the image of the flag can be downloaded from. The image itself
    /// is not part of a country: whoever shows it asks a
    /// ``FlagImageRepository`` for it.
    public let flagImageURL: URL?

    /// The capital cities. Most countries have one, some have several and a few have none.
    public let capitals: [String]

    /// The part of the world the country belongs to, such as "Europe".
    public let region: String?

    /// A finer division of ``region``, such as "Southern Europe".
    public let subregion: String?

    /// The number of inhabitants.
    public let population: Int?

    /// The names of the languages spoken in the country.
    public let languages: [String]

    public init(
        id: String,
        name: String,
        officialName: String? = nil,
        flagEmoji: String? = nil,
        flagImageURL: URL? = nil,
        capitals: [String] = [],
        region: String? = nil,
        subregion: String? = nil,
        population: Int? = nil,
        languages: [String] = []
    ) {
        self.id = id
        self.name = name
        self.officialName = officialName
        self.flagEmoji = flagEmoji
        self.flagImageURL = flagImageURL
        self.capitals = capitals
        self.region = region
        self.subregion = subregion
        self.population = population
        self.languages = languages
    }
}
