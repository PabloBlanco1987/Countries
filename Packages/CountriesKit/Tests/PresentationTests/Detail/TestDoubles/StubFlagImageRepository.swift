import CountriesDomain
import Foundation
import Testing

/// A hand-written double of `FlagImageRepository` that answers each request
/// with the next of its canned answers, and records the addresses it is asked
/// for.
///
/// An answer is used once. A request that finds none left is one the test did
/// not expect: it fails the test, instead of getting an answer that was meant
/// for another request.
///
/// It is an actor because a repository is shared across tasks: the recorded
/// addresses and the answers need protection, and the compiler checks it.
actor StubFlagImageRepository: FlagImageRepository {
    /// The addresses of the images it was asked for, in order.
    private(set) var requestedURLs: [URL] = []

    private var answers: [Result<Data, any Error>]

    /// - Parameter answers: What the requests get, in the order they arrive.
    init(answering answers: Result<Data, any Error>...) {
        self.answers = answers
    }

    func flagImage(at url: URL) async throws -> Data {
        requestedURLs.append(url)
        try #require(!answers.isEmpty, "The view model asked for an image that the test did not expect")

        return try answers.removeFirst().get()
    }
}
