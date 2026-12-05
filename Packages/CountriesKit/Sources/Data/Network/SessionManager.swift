import Foundation

/// The network session of the app: the one place that knows where the API
/// lives, how the app identifies itself to it and how requests travel.
///
/// The app creates a single instance in its composition root and injects it,
/// so every request shares one `URLSession` and one configuration. It is a
/// class because it stands for that shared resource, and it is `Sendable`
/// because nothing in it changes after `init`.
///
/// A session manager only transports. It turns an ``Endpoint`` into a signed
/// request, sends it and hands back whatever the server answered, whichever
/// the status code. Giving that answer a meaning is the job of
/// ``NetworkClient``. A request for a file outside the API travels the same
/// way, except that it is not signed.
public final class SessionManager: Sendable {
    private let baseURL: URL
    private let apiKey: APIKey
    private let session: URLSession

    /// - Parameters:
    ///   - baseURL: The root that the path of every endpoint is appended to.
    ///   - apiKey: The credential every request is signed with.
    ///   - configuration: The behavior of the session. The default is the one
    ///     the app uses; tests pass their own to answer requests without a
    ///     network.
    public init(
        baseURL: URL,
        apiKey: APIKey,
        configuration: URLSessionConfiguration = SessionManager.defaultConfiguration
    ) {
        self.baseURL = baseURL
        self.apiKey = apiKey
        session = URLSession(configuration: configuration)
    }
}

// MARK: - Configuration

extension SessionManager {
    /// The configuration the app makes its requests with. Each call returns a
    /// new value, because a configuration can be modified.
    public static var defaultConfiguration: URLSessionConfiguration {
        // Ephemeral: the session writes nothing about its requests to disk.
        let configuration = URLSessionConfiguration.ephemeral

        // The only caches of the app are the ones of its repositories, which
        // decide when an entry expires. An HTTP cache underneath would answer
        // requests a repository believes it is sending to the network.
        configuration.urlCache = nil
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData

        // Searching is interactive, so a request fails early rather than leave
        // the user waiting: at once when the device is offline, after 15
        // seconds without receiving data and after 30 seconds in total.
        configuration.waitsForConnectivity = false
        configuration.timeoutIntervalForRequest = 15
        configuration.timeoutIntervalForResource = 30

        return configuration
    }
}

// MARK: - Sending requests

extension SessionManager {
    /// Sends the request that `endpoint` describes and returns the answer of
    /// the server, successful or not: its body and its HTTP response.
    ///
    /// - Throws: ``NetworkError/transport(_:)`` when no answer arrives,
    ///   ``NetworkError/nonHTTPResponse`` when the answer is not HTTP, or
    ///   `CancellationError` when the calling task is cancelled, which also
    ///   cancels the request in flight.
    func data<Response>(for endpoint: Endpoint<Response>) async throws -> (Data, HTTPURLResponse) {
        guard let url = url(for: endpoint) else {
            throw NetworkError.transport(.badURL)
        }
        return try await send(signedRequest(for: url))
    }

    /// Requests `url` as it is and returns the answer of the server,
    /// successful or not: its body and its HTTP response.
    ///
    /// This is how the app downloads a file that an answer of the API points
    /// to, such as the image of a flag, which lives on a server of its own.
    /// The request travels through the same session as every other, but it
    /// does not carry the key of the app: the key identifies the app to the
    /// API, and nobody else gets to see it.
    ///
    /// - Throws: The same errors as ``data(for:)``.
    func data(from url: URL) async throws -> (Data, HTTPURLResponse) {
        try await send(URLRequest(url: url))
    }

    /// Sends `request` through the session and returns whatever the server
    /// answered.
    private func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        // `URLSession` does not refuse a task that is already cancelled: it
        // starts loading the request and cancels it right away. Checking first
        // guarantees that nothing is sent for work nobody is waiting for.
        try Task.checkCancellation()

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch let error as URLError where error.code == .cancelled {
            // `URLSession` reports a cancelled task with an error of its own.
            // Translating it lets the layers above recognize a cancellation the
            // way Swift concurrency reports it, and not mistake it for a failure.
            throw CancellationError()
        } catch let error as URLError {
            throw NetworkError.transport(error.code)
        }

        guard let httpResponse = response as? HTTPURLResponse else {
            throw NetworkError.nonHTTPResponse
        }
        return (data, httpResponse)
    }

    /// The URL of `endpoint`: the base URL, then its path, then its query.
    /// `nil` only if the base URL cannot take a path and a query.
    private func url<Response>(for endpoint: Endpoint<Response>) -> URL? {
        let location = baseURL.appending(path: endpoint.path)
        guard var components = URLComponents(url: location, resolvingAgainstBaseURL: false) else {
            return nil
        }

        if !endpoint.queryItems.isEmpty {
            components.queryItems = endpoint.queryItems

            // `URLComponents` leaves "+" untouched, because a URL allows it in a
            // query. The API, like an HTML form, reads it as a space, so a "+"
            // that belongs to the text has to travel encoded.
            components.percentEncodedQuery = components.percentEncodedQuery?
                .replacingOccurrences(of: "+", with: "%2B")
        }
        return components.url
    }

    /// A `GET` for `url` that carries the key of the app.
    private func signedRequest(for url: URL) -> URLRequest {
        var request = URLRequest(url: url)
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        // The key travels in a header and never in the URL: URLs end up in logs,
        // caches and proxies, and headers do not.
        request.setValue("Bearer \(apiKey.rawValue)", forHTTPHeaderField: "Authorization")
        return request
    }
}
