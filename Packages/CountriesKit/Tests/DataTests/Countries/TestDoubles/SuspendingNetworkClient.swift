@testable import CountriesData
import Testing

/// A hand-written double of `NetworkClient` whose request stays in flight until
/// the test lets it finish.
///
/// It lets a test cancel a search at a known point, while its request is in
/// flight, without sleeping or guessing how long anything takes. Both sides
/// wait on continuations, and the actor orders them: a call from the test runs
/// only once the request has let go of the actor, that is, once it is
/// suspended.
actor SuspendingNetworkClient: NetworkClient {
    private let answer: CountryListDTO
    private let honorsCancellation: Bool
    private var requestInFlight: CheckedContinuation<Void, Never>?
    private var flightObserver: CheckedContinuation<Void, Never>?

    /// - Parameters:
    ///   - answer: What the request gets when the test lets it finish.
    ///   - honorsCancellation: Whether a request whose task was cancelled while
    ///     in flight throws `CancellationError`, as the client of the app does,
    ///     or gets its answer regardless, as when the answer and the
    ///     cancellation cross on the way.
    init(answering answer: CountryListDTO, honorsCancellation: Bool) {
        self.answer = answer
        self.honorsCancellation = honorsCancellation
    }

    func send<Response>(_ endpoint: Endpoint<Response>) async throws -> Response {
        // The continuation does not react to cancellation: only the test resumes it.
        await withCheckedContinuation { continuation in
            requestInFlight = continuation
            flightObserver?.resume()
            flightObserver = nil
        }

        if honorsCancellation {
            try Task.checkCancellation()
        }
        return try #require(answer as? Response)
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
}
