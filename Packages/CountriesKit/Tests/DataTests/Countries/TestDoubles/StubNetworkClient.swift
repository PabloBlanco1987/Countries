@testable import CountriesData
import Testing

/// A hand-written double of `NetworkClient` that answers each request with the
/// next of its canned answers, and counts the requests it receives.
///
/// An answer is used once. A request that finds none left is one the test did
/// not expect: it fails the test, instead of getting an answer that was meant
/// for another request.
///
/// It is an actor because a network client is shared across tasks: the count
/// and the answers need protection, and the compiler checks it.
actor StubNetworkClient: NetworkClient {
    private(set) var requestCount = 0
    private var answers: [Result<CountryListDTO, any Error>]

    /// - Parameter answers: What the requests get, in the order they arrive.
    init(answering answers: Result<CountryListDTO, any Error>...) {
        self.answers = answers
    }

    func send<Response>(_ endpoint: Endpoint<Response>) async throws -> Response {
        requestCount += 1
        try #require(!answers.isEmpty, "The repository made a request that the test did not expect")

        let answer = try answers.removeFirst().get()
        return try #require(answer as? Response)
    }
}
