import CountriesDomain
import Foundation

extension Endpoint where Response == CountryListDTO {
    /// The search of countries by name.
    ///
    /// It takes a ``SearchQuery`` and not a text, so it cannot be built for an
    /// empty search. The API answers one with a 400, and disables a free
    /// account when too many of its requests fail that way.
    ///
    /// The answer is a single page. A search that matches more countries than a
    /// page holds is cut there, in the alphabetical order of the API, and the
    /// app does not ask for the pages that follow. Only the broadest texts get
    /// that far, such as "of" or "republic", which most official names
    /// contain. What helps then is a narrower search: fetching every page would
    /// spend up to three requests, out of a quota of a thousand a month, on the
    /// searches that say the least.
    static func countries(matching query: SearchQuery) -> Endpoint {
        // What `CountryDTO` reads, and nothing else. A complete country has
        // more than thirty fields, most of them with fields of their own, and
        // weighs close to 8 KB. A search returns up to a hundred of them.
        let responseFields = [
            "uuid",
            "names.common",
            "names.official",
            "flag.emoji",
            "flag.url_png",
            "capitals.name",
            "region",
            "subregion",
            "population",
            "languages.name",
        ]

        return Endpoint(
            // `name` searches the common, official, alternate and native names
            // of every country at once: "united" also finds Mexico, the United
            // Mexican States.
            path: "name",
            queryItems: [
                URLQueryItem(name: "q", value: query.value),
                // A page has 25 countries unless the request says otherwise,
                // and 100 is the most the free plan allows.
                URLQueryItem(name: "limit", value: "100"),
                URLQueryItem(name: "response_fields", value: responseFields.joined(separator: ",")),
            ]
        )
    }
}
