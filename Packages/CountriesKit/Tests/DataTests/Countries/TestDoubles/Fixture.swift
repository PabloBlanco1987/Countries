import Foundation
import Testing

/// Answers of the real API, saved as they arrived. The tests read them from
/// the bundle, so what they prove is proved against the API and not against
/// what its documentation says.
///
/// Each case says which request it is the answer to. The requests were sent
/// with `curl`, adding `pretty=1` to make the JSON readable.
enum Fixture: String {
    /// The search of the app for "united", which matches seven countries. It
    /// is the request of `Endpoint.countries(matching:)`.
    case searchUnited = "search-united"

    /// The search of the app for "zzzzqqqq", which matches nothing.
    case searchNoResults = "search-no-results"

    /// `name?q=s%C3%A3o%20tom%C3%A9&limit=1`: a search without
    /// `response_fields`, which the API answers with every field it has for a
    /// country.
    case searchSaoTomeFull = "search-sao-tome-full"

    /// A search signed with a key the API does not know. The answer came with
    /// a 401.
    case errorInvalidKey = "error-invalid-key"

    /// The body of the answer.
    func data() throws -> Data {
        let url = try #require(
            Bundle.module.url(forResource: rawValue, withExtension: "json", subdirectory: "Fixtures"),
            "There is no fixture named \(rawValue).json"
        )
        return try Data(contentsOf: url)
    }

    /// The body of the answer as text, which is how `StubServer` takes it.
    func text() throws -> String {
        String(decoding: try data(), as: UTF8.self)
    }
}
