import CountriesData
import Foundation
import Testing

/// `SessionManager` has no public way of sending a request, so these tests
/// drive it as the app does, through a `DefaultNetworkClient`, and look at what
/// reaches the server.
@Suite("SessionManager")
struct SessionManagerTests {
    // MARK: - The request

    @Test("Requests the base URL of the API, followed by the path and the query of the endpoint")
    func requestsTheURLOfTheEndpoint() async throws {
        let server = try StubServer(answering: .sample, at: .restCountriesAPI)
        let endpoint = Endpoint<Sample>(path: "name", queryItems: [URLQueryItem(name: "q", value: "united")])

        _ = try await server.makeClient().send(endpoint)

        let request = try server.receivedRequest()
        #expect(request.url?.absoluteString == "https://api.restcountries.com/countries/v5/name?q=united")
    }

    @Test(
        "Encodes the text of a parameter so that the API reads it back as it was written",
        arguments: [
            ("united states", "united%20states"),
            ("côte d'ivoire", "c%C3%B4te%20d'ivoire"),
            ("日本", "%E6%97%A5%E6%9C%AC"),
            // The API reads "+" as a space, so one that belongs to the text is encoded.
            ("a+b", "a%2Bb"),
            // Characters that would otherwise end the parameter or the query.
            ("trinidad & tobago", "trinidad%20%26%20tobago"),
            ("a=b", "a%3Db"),
            ("a#b", "a%23b"),
            ("100%", "100%25"),
        ]
    )
    func encodesTheTextOfAParameter(text: String, encoded: String) async throws {
        let server = try StubServer(answering: .sample)
        let endpoint = Endpoint<Sample>(path: "name", queryItems: [URLQueryItem(name: "q", value: text)])

        _ = try await server.makeClient().send(endpoint)

        let request = try server.receivedRequest()
        #expect(request.url?.absoluteString == "\(server.baseURL.absoluteString)/name?q=\(encoded)")
    }

    @Test("Sends the parameters in the order of the endpoint, and the commas of a list as they are")
    func sendsTheParametersInOrder() async throws {
        let server = try StubServer(answering: .sample)
        let endpoint = Endpoint<Sample>(
            path: "name",
            queryItems: [
                URLQueryItem(name: "q", value: "ab"),
                URLQueryItem(name: "response_fields", value: "names.common,flag.emoji"),
                URLQueryItem(name: "limit", value: "100"),
            ]
        )

        _ = try await server.makeClient().send(endpoint)

        let request = try server.receivedRequest()
        #expect(
            request.url?.absoluteString
                == "\(server.baseURL.absoluteString)/name?q=ab&response_fields=names.common,flag.emoji&limit=100"
        )
    }

    @Test("Adds no query to an endpoint without parameters")
    func addsNoQueryWithoutParameters() async throws {
        let server = try StubServer(answering: .sample)

        _ = try await server.makeClient().send(Endpoint<Sample>(path: "name"))

        let request = try server.receivedRequest()
        #expect(request.url?.absoluteString == "\(server.baseURL.absoluteString)/name")
    }

    @Test("Sends a GET that asks for JSON")
    func sendsAGETThatAsksForJSON() async throws {
        let server = try StubServer(answering: .sample)

        _ = try await server.makeClient().send(.sample)

        let request = try server.receivedRequest()
        #expect(request.httpMethod == "GET")
        #expect(request.value(forHTTPHeaderField: "Accept") == "application/json")
    }

    @Test("Signs the request with the key as a bearer token, and keeps the key out of the URL")
    func signsTheRequestWithTheKey() async throws {
        let server = try StubServer(answering: .sample)
        let endpoint = Endpoint<Sample>(path: "name", queryItems: [URLQueryItem(name: "q", value: "spain")])

        _ = try await server.makeClient().send(endpoint)

        let request = try server.receivedRequest()
        let url = try #require(request.url)
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer \(StubServer.apiKey)")
        #expect(!url.absoluteString.contains(StubServer.apiKey))
    }

    // MARK: - A file outside the API

    @Test("Requests a file at its own address, whichever server it is on, and asks the API for nothing")
    func requestsAFileAtItsOwnAddress() async throws {
        let api = try StubServer(answering: .sample)
        let flags = try StubServer(answering: .http(status: 200, body: "the flag of Spain"))
        let address = flags.baseURL.appending(path: "w640/es.png")

        _ = try await api.makeClient().data(from: address)

        let request = try flags.receivedRequest()
        #expect(request.url == address)
        #expect(request.httpMethod == "GET")
        #expect(api.requests.isEmpty)
    }

    @Test("Does not show the key of the app to the server of a file: the key is for the API alone")
    func keepsTheKeyFromTheServerOfAFile() async throws {
        let api = try StubServer(answering: .sample)
        let flags = try StubServer(answering: .http(status: 200, body: "the flag of Spain"))

        _ = try await api.makeClient().data(from: flags.baseURL.appending(path: "w640/es.png"))

        let request = try flags.receivedRequest()
        let url = try #require(request.url)
        let headers = request.allHTTPHeaderFields ?? [:]
        #expect(request.value(forHTTPHeaderField: "Authorization") == nil)
        #expect(!headers.values.contains { $0.contains(StubServer.apiKey) })
        #expect(!url.absoluteString.contains(StubServer.apiKey))
    }

    @Test("Reports a download that gets no answer the way it reports any other request")
    func reportsADownloadWithoutAnswer() async throws {
        let server = try StubServer(answering: .failure(.notConnectedToInternet))

        await #expect(throws: NetworkError.transport(.notConnectedToInternet)) {
            try await server.makeClient().data(from: server.sampleFileURL)
        }
    }

    @Test(
        "Cancelling the task cancels the download in flight and throws CancellationError",
        .timeLimit(.minutes(1))
    )
    func cancelsTheDownloadInFlight() async throws {
        // As in the test of a request to the API below: the download can only
        // stop because it is cancelled.
        let server = try StubServer(answering: .silence)
        let configuration = SessionManager.defaultConfiguration
        configuration.timeoutIntervalForRequest = .infinity
        configuration.timeoutIntervalForResource = .infinity
        let client = try server.makeClient(configuration: configuration)
        let address = server.sampleFileURL
        var events = server.events.makeAsyncIterator()
        let download = Task {
            try await client.data(from: address)
        }

        let eventBeforeCancelling = await events.next()
        download.cancel()
        let eventAfterCancelling = await events.next()

        #expect(eventBeforeCancelling == .requestStarted)
        try #require(eventAfterCancelling == .requestStopped)
        await #expect(throws: CancellationError.self) {
            try await download.value
        }
    }

    // MARK: - Failures of the transport

    @Test(
        "Reports a request that gets no answer with the reason URLSession gives",
        arguments: [
            URLError.Code.notConnectedToInternet,
            .timedOut,
            .networkConnectionLost,
            .cannotFindHost,
            .cannotConnectToHost,
        ]
    )
    func reportsARequestWithoutAnswer(reason: URLError.Code) async throws {
        let server = try StubServer(answering: .failure(reason))

        await #expect(throws: NetworkError.transport(reason)) {
            try await server.makeClient().send(.sample)
        }
    }

    @Test("Reports an answer that is not HTTP")
    func reportsAnAnswerThatIsNotHTTP() async throws {
        let server = try StubServer(answering: .nonHTTP)

        await #expect(throws: NetworkError.nonHTTPResponse) {
            try await server.makeClient().send(.sample)
        }
    }

    // MARK: - Cancellation

    @Test(
        "Cancelling the task cancels the request in flight and throws CancellationError",
        .timeLimit(.minutes(1))
    )
    func cancelsTheRequestInFlight() async throws {
        // The server never answers and the session never gives up, so the
        // request can only stop because it is cancelled.
        let server = try StubServer(answering: .silence)
        let configuration = SessionManager.defaultConfiguration
        configuration.timeoutIntervalForRequest = .infinity
        configuration.timeoutIntervalForResource = .infinity
        let client = try server.makeClient(configuration: configuration)
        var events = server.events.makeAsyncIterator()
        let request = Task {
            try await client.send(.sample)
        }

        let eventBeforeCancelling = await events.next()
        request.cancel()
        let eventAfterCancelling = await events.next()

        #expect(eventBeforeCancelling == .requestStarted)
        // Required before awaiting the task: if the request were still open,
        // the task would never finish, and neither would the test.
        try #require(eventAfterCancelling == .requestStopped)
        await #expect(throws: CancellationError.self) {
            try await request.value
        }
    }

    @Test("Sends nothing for a task that is already cancelled")
    func sendsNothingForACancelledTask() async throws {
        let server = try StubServer(answering: .sample)
        let client = try server.makeClient()
        let request = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try await client.send(.sample)
        }

        await #expect(throws: CancellationError.self) {
            try await request.value
        }
        // Had the cancelled request been sent, it would reach the server before
        // this one, which therefore is the only one the server has seen.
        _ = try await client.send(.sample)
        #expect(server.requests.count == 1)
    }

    // MARK: - Configuration

    @Test("By default, keeps no HTTP cache, so that the cache of the app is the only one")
    func keepsNoHTTPCacheByDefault() {
        let configuration = SessionManager.defaultConfiguration

        #expect(configuration.urlCache == nil)
        #expect(configuration.requestCachePolicy == .reloadIgnoringLocalCacheData)
    }

    @Test("By default, fails early instead of waiting for a connection or for a slow server")
    func failsEarlyByDefault() {
        let configuration = SessionManager.defaultConfiguration

        #expect(configuration.waitsForConnectivity == false)
        #expect(configuration.timeoutIntervalForRequest == 15)
        #expect(configuration.timeoutIntervalForResource == 30)
    }
}
