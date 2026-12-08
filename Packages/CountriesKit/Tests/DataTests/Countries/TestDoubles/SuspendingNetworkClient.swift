@testable import CountriesData
import Foundation
import Testing

/// A hand-written double of `NetworkClient` whose request stays in flight until
/// the test lets it finish.
///
/// It lets a test cancel a request at a known point without sleeping: the
/// actor orders both sides, so a call from the test runs only once the request
/// is suspended.
actor SuspendingNetworkClient: NetworkClient {
    private let answer: any Sendable
    private let honorsCancellation: Bool
    private var requestInFlight: CheckedContinuation<Void, Never>?
    private var flightObserver: CheckedContinuation<Void, Never>?

    /// - Parameters:
    ///   - answer: What the request gets when the test lets it finish.
    ///   - honorsCancellation: Whether a cancelled request throws
    ///     `CancellationError`, as the app's client does, or still gets its
    ///     answer, as when both cross on the way.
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

    /// Suspends the request until the test lets it finish, then throws if it
    /// was cancelled and cancellation is honored.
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
