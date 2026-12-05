/// A country as the API describes it, cut down to the fields the app reads.
///
/// The names and the nesting are the ones of the API. Every field is optional
/// because the schema of the API requires none of them: asked for fewer fields,
/// for instance, it answers with countries that lack the others. Whatever else
/// a country carries is ignored.
struct CountryDTO: Decodable, Sendable {
    let uuid: String?
    let names: Names?
    let flag: Flag?
    let capitals: [Capital]?
    let region: String?
    let subregion: String?
    let population: Int?
    let languages: [Language]?

    struct Names: Decodable, Sendable {
        let common: String?
        let official: String?
    }

    struct Flag: Decodable, Sendable {
        let emoji: String?

        /// The address of the flag as a PNG image.
        ///
        /// It is read as a text and not as a `URL`. The API writes a text it
        /// has no value for as an empty one, which is not a URL: decoding it
        /// would fail, and the country would be lost with it.
        let urlPNG: String?

        /// `url_png` is the only name the API does not spell the way Swift
        /// spells its own.
        enum CodingKeys: String, CodingKey {
            case emoji
            case urlPNG = "url_png"
        }
    }

    struct Capital: Decodable, Sendable {
        let name: String?
    }

    struct Language: Decodable, Sendable {
        let name: String?
    }
}
