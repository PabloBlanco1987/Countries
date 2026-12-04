import CountriesData
import Foundation
import os
import Testing

/// A stand-in for the API, for the length of one test.
///
/// It answers the requests of a real `URLSession` from inside the process,
/// through a `URLProtocol`, so the tests exercise the network layer whole and
/// nothing reaches the network.
///
/// Swift Testing runs tests in parallel, and `URLSession` creates the protocol
/// objects itself, so only the request can tell the requests of one test from
/// those of another. Each server therefore has a host of its own: a request is
/// answered by, and recorded for, the server of its host, and no test shares
/// state with another.
final class StubServer: Sendable {
    /// How a server reacts to a request.
    enum Answer: Sendable {
        /// An HTTP response with this status code and body.
        case http(status: Int, body: String = "")

        /// A response that is not HTTP.
        case nonHTTP

        /// No response: the request fails the way `URLSession` reports a
        /// failure of the transport.
        case failure(URLError.Code)

        /// Nothing at all: the server leaves the request open.
        case silence
    }

    /// What happens to a request, as the URL loading system reports it.
    enum Event: Equatable, Sendable {
        /// The server received the request, which is now in flight.
        case requestStarted

        /// The URL loading system gave the request up, because it finished or
        /// because it was cancelled.
        case requestStopped
    }

    /// Where the server lives. It ends in the same path as the real API.
    let baseURL: URL

    /// The events of the requests, in order. They are buffered, so a test can
    /// await one without sleeping and without missing it.
    let events: AsyncStream<Event>

    private let host: String
    private let route: Route

    /// Creates a server that gives `answer` to every request.
    ///
    /// - Parameter baseURL: Where the server lives. By default, at a host that
    ///   no other server has, under the top-level domain reserved for tests.
    init(answering answer: Answer, at baseURL: URL? = nil) throws {
        let baseURL = try baseURL ?? #require(URL(string: "https://\(UUID().uuidString.lowercased()).test/countries/v5"))
        let host = try #require(baseURL.host())
        let (events, continuation) = AsyncStream.makeStream(of: Event.self)
        let route = Route(answer: answer, events: continuation)

        let isTheOnlyServerOfItsHost = Self.routes.withLock { routes in
            guard routes[host] == nil else { return false }
            routes[host] = route
            return true
        }
        try #require(isTheOnlyServerOfItsHost, "Two servers share \(host): each would answer the requests of the other")

        self.baseURL = baseURL
        self.events = events
        self.host = host
        self.route = route
    }

    deinit {
        Self.routes.withLock { [host] in $0[host] = nil }
        route.events.finish()
    }

    /// The requests the server has received, in order.
    var requests: [URLRequest] {
        route.requests.withLock { $0 }
    }

    /// The request the server has received, when it is exactly one.
    func receivedRequest() throws -> URLRequest {
        let requests = requests
        try #require(requests.count == 1)
        return requests[0]
    }
}

// MARK: - A client for the server

extension StubServer {
    /// The key that the clients of the tests sign their requests with.
    static let apiKey = "rc_test_key"

    /// A client assembled like the one of the app, except that its session
    /// talks to this server instead of the network.
    ///
    /// - Parameter configuration: The behavior of the session, for the tests
    ///   that need it to differ from the one of the app.
    func makeClient(
        decoder: JSONDecoder = JSONDecoder(),
        configuration: URLSessionConfiguration = SessionManager.defaultConfiguration
    ) throws -> DefaultNetworkClient {
        configuration.protocolClasses = [StubURLProtocol.self]

        let sessionManager = SessionManager(
            baseURL: baseURL,
            apiKey: try #require(APIKey(Self.apiKey)),
            configuration: configuration
        )
        return DefaultNetworkClient(sessionManager: sessionManager, decoder: decoder)
    }
}

// MARK: - Routing

private extension StubServer {
    /// What the protocol needs to play the part of one server.
    struct Route: Sendable {
        let answer: Answer
        let events: AsyncStream<Event>.Continuation
        let requests = OSAllocatedUnfairLock(initialState: [URLRequest]())
    }

    /// The routes of the servers that are alive, by host. `URLSession` calls
    /// the protocol on threads of its own, hence the lock.
    static let routes = OSAllocatedUnfairLock(initialState: [String: Route]())

    static func route(for request: URLRequest) -> Route? {
        guard let host = request.url?.host() else { return nil }
        return routes.withLock { $0[host] }
    }
}

/// The `URLProtocol` behind every server. `URLSession` asks it to load each
/// request, and it plays the part of the server the request is addressed to.
private final class StubURLProtocol: URLProtocol {
    override class func canInit(with request: URLRequest) -> Bool {
        true
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override func startLoading() {
        let request = request
        guard let url = request.url, let route = StubServer.route(for: request) else {
            // A request that no server expects fails, rather than reach the network.
            client?.urlProtocol(self, didFailWithError: URLError(.cannotFindHost))
            return
        }

        route.requests.withLock { $0.append(request) }
        route.events.yield(.requestStarted)

        switch route.answer {
        case let .http(status, body):
            let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: "HTTP/1.1", headerFields: nil)
            respond(with: response, body: body)
        case .nonHTTP:
            let response = URLResponse(url: url, mimeType: nil, expectedContentLength: 0, textEncodingName: nil)
            respond(with: response, body: "")
        case let .failure(code):
            client?.urlProtocol(self, didFailWithError: URLError(code))
        case .silence:
            break
        }
    }

    override func stopLoading() {
        StubServer.route(for: request)?.events.yield(.requestStopped)
    }

    private func respond(with response: URLResponse?, body: String) {
        guard let response else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(body.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
}
