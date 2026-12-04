import Foundation

/// A request the API can answer, and the model its answer decodes into.
///
/// An endpoint is relative. It says which resource and with which parameters,
/// never where the API lives or how the app identifies itself: the base URL
/// and the key belong to ``SessionManager``, which knows them once for every
/// request.
///
/// `Response` is not stored. It ties a request to the type of its answer at
/// the place where the endpoint is declared, so a caller cannot ask for one
/// thing and decode another, and ``NetworkClient/send(_:)`` needs no type
/// argument.
///
/// Every endpoint is a `GET`, because the API is read-only.
public struct Endpoint<Response: Decodable & Sendable>: Sendable {
    /// The path of the resource, relative to the base URL of the API, such as
    /// `name`.
    public let path: String

    /// The parameters of the request, in the order in which they are sent.
    /// Names and values are plain text: encoding them for a URL is not the
    /// caller's job.
    public let queryItems: [URLQueryItem]

    public init(path: String, queryItems: [URLQueryItem] = []) {
        self.path = path
        self.queryItems = queryItems
    }
}
