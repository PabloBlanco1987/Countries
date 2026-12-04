import Foundation

/// The ways a request to the API can fail, told apart by where it failed: on
/// the way to the server, in the answer of the server or in reading that
/// answer.
///
/// The cases speak HTTP on purpose. This layer reports what happened; what it
/// means for the user is decided by the repository, which translates each case
/// into an error of the domain.
///
/// A cancelled request is not one of them. It throws `CancellationError`, like
/// any other cancelled task.
public enum NetworkError: Error, Equatable, Sendable {
    /// No answer arrived: the device is offline, the server cannot be reached
    /// or it took too long. The code is the reason, as `URLSession` gives it.
    case transport(URLError.Code)

    /// The answer is not an HTTP response, so it has no status code to read.
    /// `URLSession` answers HTTP requests with an `HTTPURLResponse`, but its
    /// API only promises a `URLResponse`: this case stands in for a forced
    /// cast.
    case nonHTTPResponse

    /// The server refused to serve the app, with a 401 or a 403. A 401 means
    /// that the key is missing or not valid. A 403 means that the key is known
    /// but its account may not make the request, for instance because it is
    /// suspended or over its monthly quota. `errors` says which.
    case unauthorized(statusCode: Int, errors: [APIError])

    /// The server received more requests than it accepts in a period of time,
    /// and answered 429. The limit is enforced before the API, so the answer
    /// carries none of its errors.
    case tooManyRequests

    /// The server answered with any other status code that is not a success.
    case unexpectedStatus(statusCode: Int, errors: [APIError])

    /// The server answered with a success, but its body is not the model the
    /// endpoint expects. `reason` describes the decoding failure for whoever
    /// debugs it; it is not meant to be shown or compared.
    case undecodableBody(reason: String)
}
