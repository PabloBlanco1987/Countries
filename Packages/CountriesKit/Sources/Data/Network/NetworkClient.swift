/// The way repositories talk to the API: they name an endpoint and receive the
/// model it promises, or an error that says what went wrong.
///
/// Repositories depend on this protocol and not on `URLSession`, so their
/// tests can replace the network with a double written by hand.
public protocol NetworkClient: Sendable {
    /// Requests `endpoint` and returns its answer, decoded.
    ///
    /// - Throws: ``NetworkError`` when the request fails, or
    ///   `CancellationError` when the calling task is cancelled, in which case
    ///   the request in flight is cancelled too. The function uses untyped
    ///   `throws` for the same reason as the domain: `throws(NetworkError)`
    ///   would leave no room for `CancellationError`.
    func send<Response>(_ endpoint: Endpoint<Response>) async throws -> Response
}
