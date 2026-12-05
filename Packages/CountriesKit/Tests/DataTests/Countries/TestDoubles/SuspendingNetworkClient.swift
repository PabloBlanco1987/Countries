@testable import CountriesData
import Foundation
import Testing

/// A hand-written double of `NetworkClient` whose request stays in flight until
/// the test lets it finish.
///
/// It lets a test cancel a request at a known point, while it is in flight,
/// without sleeping or guessing how long anything takes. Both sides wait on
/// continuations, and the actor orders them: a call from the test runs only
/// once the request has let go of the actor, that is, once it is suspended.
actor SuspendingNetworkClient: NetworkClient {
    private let answer: any Sendable
    private let honorsCancellation: Bool
    private var requestInFlight: CheckedContinuation<Void, Never>?
    private var flightObserver: CheckedContinuation<Void, Never>?

    /// - Parameters:
    ///   - answer: What the request to the API gets when the test lets it
    ///     finish.
    ///   - honorsCancellation: Whether a request whose task was cancelled while
    ///     in flight throws `CancellationError`, as the client of the app does,
    ///     or gets its answer regardless, as when the answer and the
    ///     cancellation cross on the way.
    init(answering answer: CountryListDTO, honorsCancellation: Bool) {
        self.answer = answer
        self.honorsCancellation = honorsCancellation
    }

    /// - Parameters:
    ///   - file: What the download gets when the test lets it finish.
    ///   - honorsCancellation: As in `init(answering:honorsCancellation:)`.
    init(downloading file: Data, honorsCancellation: Bool) {
        answer = file
        self.honorsCancellation = honorsCancellation
    }

    func send<Response>(_ endpoint: Endpoint<Response>) async throws -> Response {
        try await stayInFlight()
        return try #require(answer as? Response)
    }

    func data(from url: URL) async throws -> Data {
        try await stayInFlight()
        return try #require(answer as? Data)
    }

    /// Returns once a request is in flight, whether it got there before or
    /// after this call.
    func waitUntilRequestIsInFlight() async {
        guard requestInFlight == nil else { return }
        await withCheckedContinuation { flightObserver = $0 }
    }

    /// Lets the request in flight finish.
    func finishRequest() {
        requestInFlight?.resume()
        requestInFlight = nil
    }

    /// Suspends the request until the test lets it finish, and then ends it
    /// the way a cancelled request ends, if it was cancelled and the client
    /// honors it.
    private func stayInFlight() async throws {
        // The continuation does not react to cancellation: only the test resumes it.
        await withCheckedContinuation { continuation in
            requestInFlight = continuation
            flightObserver?.resume()
            flightObserver = nil
        }

        if honorsCancellation {
            try Task.checkCancellation()
        }
    }
}
