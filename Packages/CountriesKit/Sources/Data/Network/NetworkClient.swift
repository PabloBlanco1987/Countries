import Foundation

/// The way repositories talk to the network. They name an endpoint of the API
/// and receive the model it promises, or they give the address of a file and
/// receive its contents. Either way, a failure is an error that says what went
/// wrong.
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

    /// Downloads the file at `url` and returns its contents, as they arrived.
    ///
    /// The file does not have to be on the server of the API. This is how a
    /// repository gets what an answer of the API only points to, such as the
    /// image of a flag.
    ///
    /// - Throws: ``NetworkError`` when the request fails, or
    ///   `CancellationError` when the calling task is cancelled, as in
    ///   ``send(_:)``.
    func data(from url: URL) async throws -> Data
}
