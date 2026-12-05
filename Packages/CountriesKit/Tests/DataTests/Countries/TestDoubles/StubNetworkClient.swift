@testable import CountriesData
import Foundation
import Testing

/// A hand-written double of `NetworkClient` that answers each request with the
/// next of its canned answers, and counts the requests it receives.
///
/// A test gives it either the answers of the API or the files to download,
/// depending on which repository it is testing.
///
/// An answer is used once. A request that finds none left is one the test did
/// not expect: it fails the test, instead of getting an answer that was meant
/// for another request.
///
/// It is an actor because a network client is shared across tasks: the count
/// and the answers need protection, and the compiler checks it.
actor StubNetworkClient: NetworkClient {
    private(set) var requestCount = 0

    /// The addresses of the files it was asked for, in order.
    private(set) var requestedURLs: [URL] = []

    private var answers: [Result<CountryListDTO, any Error>]
    private var files: [Result<Data, any Error>]

    /// - Parameter answers: What the requests to the API get, in the order
    ///   they arrive.
    init(answering answers: Result<CountryListDTO, any Error>...) {
        self.answers = answers
        files = []
    }

    /// - Parameter files: What the downloads get, in the order they arrive.
    init(downloading files: Result<Data, any Error>...) {
        answers = []
        self.files = files
    }

    func send<Response>(_ endpoint: Endpoint<Response>) async throws -> Response {
        requestCount += 1
        try #require(!answers.isEmpty, "The repository made a request that the test did not expect")

        let answer = try answers.removeFirst().get()
        return try #require(answer as? Response)
    }

    func data(from url: URL) async throws -> Data {
        requestCount += 1
        requestedURLs.append(url)
        try #require(!files.isEmpty, "The repository asked for a file that the test did not expect")

        return try files.removeFirst().get()
    }
}
