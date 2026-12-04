/// One of the errors the API lists in the body of a failed response.
///
/// It is a detail attached to a ``NetworkError``, not an error that is thrown.
/// Both fields are optional so that an entry is kept even when the API leaves
/// one of them out.
public struct APIError: Decodable, Equatable, Sendable {
    /// An identifier meant for programs, such as `general.auth_key_not_found`.
    /// The API keeps it stable, so this is the field to branch on.
    public let code: String?

    /// An explanation meant for developers. Its wording can change, and it is
    /// not written for the users of the app.
    public let message: String?

    public init(code: String?, message: String?) {
        self.code = code
        self.message = message
    }
}

/// The body of a failed response, as the API sends it:
/// `{"errors": [{"code": "…", "message": "…"}]}`.
struct APIErrorEnvelope: Decodable {
    let errors: [APIError]
}
