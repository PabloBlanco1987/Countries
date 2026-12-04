/// A list of countries as the API sends it:
/// `{"data": {"objects": […], "meta": {…}}}`.
///
/// Every request for countries is answered with this envelope, and a search
/// without matches is one whose `objects` are empty. The envelope is read
/// strictly, because the schema of the API requires `data` and `objects`: a
/// body without them is not an empty list but an answer the app does not
/// understand, and decoding it fails.
///
/// `meta` describes the page, with how many countries match and whether there
/// are more. It is not read, because the app never asks for a second page.
struct CountryListDTO: Decodable, Sendable {
    let data: Payload

    struct Payload: Decodable, Sendable {
        /// The countries, in the order of the API: alphabetical, by common name.
        ///
        /// Each of them decodes on its own. The schema of the API guarantees
        /// nothing about a country, so one that cannot be read must not take
        /// the rest of the list with it.
        let objects: [Lenient<CountryDTO>]
    }
}
