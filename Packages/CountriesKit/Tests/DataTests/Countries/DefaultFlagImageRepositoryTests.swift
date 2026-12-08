@testable import CountriesData
import CountriesDomain
import Foundation
import Testing

@Suite("DefaultFlagImageRepository")
struct DefaultFlagImageRepositoryTests {
    /// How long the repository remembers an image.
    private static let timeToLive = Duration.seconds(5 * 60)

    /// Addresses like the ones the API gives for the images of its flags.
    private static let spain = URL(string: "https://flags.restcountries.com/v5/w640/es.png")!
    private static let france = URL(string: "https://flags.restcountries.com/v5/w640/fr.png")!

    /// The repository hands a file on without looking inside, so any bytes
    /// will do for the image of a flag.
    private static let spanishFlag = Data("the flag of Spain".utf8)
    private static let frenchFlag = Data("the flag of France".utf8)

    private let clock = ManualClock()

    // MARK: - Downloading

    @Test("Downloads the image from the address it is given, and returns the file as it arrived")
    func returnsTheDownloadedImage() async throws {
        let client = StubNetworkClient(downloading: .success(Self.spanishFlag))
        let repository = makeRepository(client)

        let image = try await repository.flagImage(at: Self.spain)

        #expect(image == Self.spanishFlag)
        let requestedURLs = await client.requestedURLs
        #expect(requestedURLs == [Self.spain])
    }

    // MARK: - Cache

    @Test("Answers with an image it has already downloaded from the cache, without touching the network")
    func answersARepeatedRequestFromTheCache() async throws {
        let client = StubNetworkClient(downloading: .success(Self.spanishFlag))
        let repository = makeRepository(client)

        let first = try await repository.flagImage(at: Self.spain)
        clock.advance(by: Self.timeToLive - .nanoseconds(1))
        let second = try await repository.flagImage(at: Self.spain)

        #expect(first == Self.spanishFlag)
        #expect(second == Self.spanishFlag)
        let requestCount = await client.requestCount
        #expect(requestCount == 1)
    }

    @Test("Goes back to the network once an entry has expired, and remembers the new image instead")
    func refreshesAnExpiredEntry() async throws {
        let redrawnFlag = Data("the flag of Spain, drawn again".utf8)
        let client = StubNetworkClient(downloading: .success(Self.spanishFlag), .success(redrawnFlag))
        let repository = makeRepository(client)
        _ = try await repository.flagImage(at: Self.spain)

        clock.advance(by: Self.timeToLive)
        let refreshed = try await repository.flagImage(at: Self.spain)
        // The new entry has a life of its own, counted from the refresh.
        clock.advance(by: Self.timeToLive - .nanoseconds(1))
        let cached = try await repository.flagImage(at: Self.spain)

        #expect(refreshed == redrawnFlag)
        #expect(cached == redrawnFlag)
        let requestCount = await client.requestCount
        #expect(requestCount == 2)
    }

    @Test("Keeps the image of each address apart, and never answers one with the entry of another")
    func keepsTheImageOfEachAddressApart() async throws {
        let client = StubNetworkClient(downloading: .success(Self.spanishFlag), .success(Self.frenchFlag))
        let repository = makeRepository(client)

        let spain = try await repository.flagImage(at: Self.spain)
        let france = try await repository.flagImage(at: Self.france)
        let spainAgain = try await repository.flagImage(at: Self.spain)
        let franceAgain = try await repository.flagImage(at: Self.france)

        #expect(spain == Self.spanishFlag)
        #expect(france == Self.frenchFlag)
        #expect(spainAgain == Self.spanishFlag)
        #expect(franceAgain == Self.frenchFlag)
        let requestedURLs = await client.requestedURLs
        #expect(requestedURLs == [Self.spain, Self.france])
    }

    @Test("Does not remember an error: the next request goes back to the network")
    func doesNotCacheAnError() async throws {
        let client = StubNetworkClient(
            downloading: .failure(NetworkError.transport(.notConnectedToInternet)), .success(Self.spanishFlag)
        )
        let repository = makeRepository(client)

        await #expect(throws: FlagImageError.unavailable) {
            try await repository.flagImage(at: Self.spain)
        }
        let image = try await repository.flagImage(at: Self.spain)

        #expect(image == Self.spanishFlag)
        let requestCount = await client.requestCount
        #expect(requestCount == 2)
    }

    // MARK: - Errors

    @Test(
        "Reports every failure of the network the same way: the image is not available",
        arguments: [
            NetworkError.transport(.notConnectedToInternet),
            .transport(.timedOut),
            // What the server of the flags answers for one it does not have.
            .unauthorized(statusCode: 403, errors: []),
            .tooManyRequests,
            .nonHTTPResponse,
            .unexpectedStatus(statusCode: 404, errors: []),
            .unexpectedStatus(statusCode: 500, errors: []),
        ]
    )
    func reportsEveryFailureAsAnUnavailableImage(failure: NetworkError) async throws {
        let client = StubNetworkClient(downloading: .failure(failure))
        let repository = makeRepository(client)

        await #expect(throws: FlagImageError.unavailable) {
            try await repository.flagImage(at: Self.spain)
        }
    }

    // MARK: - Cancellation

    @Test(
        "A request cancelled while its download is in flight throws CancellationError, and nothing is remembered",
        .timeLimit(.minutes(1))
    )
    func doesNotCacheACancelledRequest() async throws {
        let client = SuspendingNetworkClient(downloading: Self.spanishFlag, honorsCancellation: true)
        let cache = TTLCache<URL, Data>()
        let repository = DefaultFlagImageRepository(networkClient: client, cache: cache)
        let request = Task {
            try await repository.flagImage(at: Self.spain)
        }

        await client.waitUntilRequestIsInFlight()
        request.cancel()
        await client.finishRequest()

        await #expect(throws: CancellationError.self) {
            try await request.value
        }
        let cached = await cache.value(for: Self.spain)
        #expect(cached == nil)
    }

    @Test(
        "An image that arrives although its request was cancelled is remembered: it has already been downloaded",
        .timeLimit(.minutes(1))
    )
    func cachesAnImageThatArrivesAfterCancellation() async throws {
        let client = SuspendingNetworkClient(downloading: Self.spanishFlag, honorsCancellation: false)
        let cache = TTLCache<URL, Data>()
        let repository = DefaultFlagImageRepository(networkClient: client, cache: cache)
        let request = Task {
            try await repository.flagImage(at: Self.spain)
        }

        await client.waitUntilRequestIsInFlight()
        request.cancel()
        await client.finishRequest()

        _ = await request.result
        let cached = await cache.value(for: Self.spain)
        #expect(cached == Self.spanishFlag)
    }

    // MARK: - End to end, through the network layer of the app

    @Test("Downloads through the network layer of the app, and remembers what it downloaded")
    func downloadsThroughTheNetworkLayerOfTheApp() async throws {
        // The API and the server of the flags are different hosts, as they are
        // for the app.
        let api = try StubServer(answering: .sample)
        let flags = try StubServer(answering: .http(status: 200, body: "the flag of Spain"))
        let address = flags.baseURL.appending(path: "w640/es.png")
        let repository = DefaultFlagImageRepository(networkClient: try api.makeClient())

        let image = try await repository.flagImage(at: address)
        let cached = try await repository.flagImage(at: address)

        #expect(image == Self.spanishFlag)
        #expect(cached == Self.spanishFlag)
        #expect(flags.requests.map(\.url) == [address])
        #expect(api.requests.isEmpty)
    }

    @Test("A flag its server does not have reaches the domain as an image that is not available")
    func reportsAFlagTheServerDoesNotHave() async throws {
        let api = try StubServer(answering: .sample)
        // The server of the flags answers 403, with a body in XML, for a flag
        // it does not have.
        let flags = try StubServer(answering: .http(status: 403, body: "<Error><Code>AccessDenied</Code></Error>"))
        let repository = DefaultFlagImageRepository(networkClient: try api.makeClient())

        await #expect(throws: FlagImageError.unavailable) {
            try await repository.flagImage(at: flags.baseURL.appending(path: "w640/zz.png"))
        }
    }
}

// MARK: - Helpers

extension DefaultFlagImageRepositoryTests {
    /// A repository that talks to `client`, with a cache that reads the time
    /// from the clock of the test.
    private func makeRepository(_ client: any NetworkClient) -> DefaultFlagImageRepository {
        DefaultFlagImageRepository(networkClient: client, cache: TTLCache(now: { [clock] in clock.now }))
    }
}
