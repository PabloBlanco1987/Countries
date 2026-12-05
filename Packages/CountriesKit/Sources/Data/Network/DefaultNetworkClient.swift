import Foundation

/// The ``NetworkClient`` of the app. It sends each endpoint through the
/// ``SessionManager`` and gives a meaning to the answer: a success is decoded
/// into the model of the endpoint, and anything else becomes a
/// ``NetworkError``. A file is downloaded through the same session and fails
/// the same way; a success hands back its contents as they arrived.
///
/// It holds no state of its own, so it is a value. The app still creates it
/// once, in its composition root, and injects it wherever a repository needs
/// the network.
public struct DefaultNetworkClient: NetworkClient {
    private let sessionManager: SessionManager
    private let decoder: JSONDecoder

    /// - Parameters:
    ///   - sessionManager: The session every request goes through.
    ///   - decoder: The decoder of the bodies. The models of the API need no
    ///     special configuration, so the default is a plain one.
    public init(sessionManager: SessionManager, decoder: JSONDecoder = JSONDecoder()) {
        self.sessionManager = sessionManager
        self.decoder = decoder
    }

    // The function is asynchronous and belongs to no actor, so the body is
    // decoded off the actor of the caller, and never on the main one.
    public func send<Response>(_ endpoint: Endpoint<Response>) async throws -> Response {
        let (body, response) = try await sessionManager.data(for: endpoint)
        try checkStatus(of: response, body: body)

        do {
            return try decoder.decode(Response.self, from: body)
        } catch {
            throw NetworkError.undecodableBody(reason: String(describing: error))
        }
    }

    public func data(from url: URL) async throws -> Data {
        let (body, response) = try await sessionManager.data(from: url)
        try checkStatus(of: response, body: body)
        return body
    }

    /// Throws the error that the status code of `response` stands for, unless
    /// it is a success. An endpoint and a file fail the same way.
    private func checkStatus(of response: HTTPURLResponse, body: Data) throws {
        switch response.statusCode {
        case 200..<300:
            return
        case 401, 403:
            throw NetworkError.unauthorized(statusCode: response.statusCode, errors: apiErrors(in: body))
        case 429:
            throw NetworkError.tooManyRequests
        default:
            throw NetworkError.unexpectedStatus(statusCode: response.statusCode, errors: apiErrors(in: body))
        }
    }

    /// The errors the API lists in the body of a failed response, or none when
    /// the body is not its error envelope. Not every failure comes from the
    /// API: the servers in front of it answer with bodies of their own.
    private func apiErrors(in body: Data) -> [APIError] {
        (try? decoder.decode(APIErrorEnvelope.self, from: body))?.errors ?? []
    }
}
