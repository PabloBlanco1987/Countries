import CountriesData
import Foundation
import Testing

@Suite("DefaultNetworkClient")
struct DefaultNetworkClientTests {
    // MARK: - Successful responses

    @Test("Decodes the body of a successful response into the model of the endpoint", arguments: [200, 299])
    func decodesASuccessfulResponse(status: Int) async throws {
        let server = try StubServer(answering: .http(status: status, body: #"{"name": "Spain"}"#))

        let sample = try await server.makeClient().send(.sample)

        #expect(sample == Sample(name: "Spain"))
    }

    @Test("Decodes with the decoder it was given")
    func decodesWithTheGivenDecoder() async throws {
        struct Capital: Decodable, Equatable, Sendable {
            let nativeName: String
        }
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let server = try StubServer(answering: .http(status: 200, body: #"{"native_name": "Madrid"}"#))

        let capital = try await server.makeClient(decoder: decoder).send(Endpoint<Capital>(path: "capitals"))

        #expect(capital == Capital(nativeName: "Madrid"))
    }

    @Test("Decodes off the main actor, even when it is the main actor that asks")
    @MainActor
    func decodesOffTheMainActor() async throws {
        struct Probe: Decodable, Sendable {
            let wasDecodedOnTheMainThread: Bool

            init(from decoder: any Decoder) throws {
                wasDecodedOnTheMainThread = Thread.isMainThread
            }
        }
        let server = try StubServer(answering: .http(status: 200, body: "{}"))

        let probe = try await server.makeClient().send(Endpoint<Probe>(path: "name"))

        #expect(!probe.wasDecodedOnTheMainThread)
    }

    @Test(
        "Reports a successful response whose body is not the model of the endpoint",
        arguments: [
            "",
            "not JSON",
            #"{"title": "Spain"}"#,
            #"[{"name": "Spain"}]"#,
        ]
    )
    func reportsAnUndecodableBody(body: String) async throws {
        let server = try StubServer(answering: .http(status: 200, body: body))

        await #expect {
            try await server.makeClient().send(.sample)
        } throws: { error in
            guard case let NetworkError.undecodableBody(reason) = error else { return false }
            return !reason.isEmpty
        }
    }

    // MARK: - Failed responses

    @Test(
        "Translates the status code of a failed response",
        arguments: [
            (400, NetworkError.unexpectedStatus(statusCode: 400, errors: [])),
            (401, .unauthorized(statusCode: 401, errors: [])),
            (403, .unauthorized(statusCode: 403, errors: [])),
            (404, .unexpectedStatus(statusCode: 404, errors: [])),
            (429, .tooManyRequests),
            (500, .unexpectedStatus(statusCode: 500, errors: [])),
            (503, .unexpectedStatus(statusCode: 503, errors: [])),
            // Not an error for HTTP, but not a success with a body to decode either.
            (304, .unexpectedStatus(statusCode: 304, errors: [])),
        ]
    )
    func translatesTheStatusCode(status: Int, error: NetworkError) async throws {
        let server = try StubServer(answering: .http(status: status))

        await #expect(throws: error) {
            try await server.makeClient().send(.sample)
        }
    }

    @Test("Attaches the errors that the API lists in the body of a failed response", arguments: FailedResponse.all)
    func attachesTheErrorsOfTheAPI(response: FailedResponse) async throws {
        let server = try StubServer(answering: .http(status: response.status, body: response.body))

        await #expect(throws: response.error) {
            try await server.makeClient().send(.sample)
        }
    }

    // MARK: - Files

    @Test("Returns the contents of a downloaded file as they arrived, without reading them", arguments: [200, 299])
    func returnsTheContentsOfAFile(status: Int) async throws {
        let server = try StubServer(answering: .http(status: status, body: "neither JSON nor meant to be"))

        let file = try await server.makeClient().data(from: server.sampleFileURL)

        #expect(file == Data("neither JSON nor meant to be".utf8))
    }

    @Test(
        "Translates the status code of a failed download the way it does for an endpoint",
        arguments: [
            (400, NetworkError.unexpectedStatus(statusCode: 400, errors: [])),
            (401, .unauthorized(statusCode: 401, errors: [])),
            // What the server of the flags answers for a flag it does not have.
            (403, .unauthorized(statusCode: 403, errors: [])),
            (404, .unexpectedStatus(statusCode: 404, errors: [])),
            (429, .tooManyRequests),
            (500, .unexpectedStatus(statusCode: 500, errors: [])),
            (304, .unexpectedStatus(statusCode: 304, errors: [])),
        ]
    )
    func translatesTheStatusCodeOfADownload(status: Int, error: NetworkError) async throws {
        // The body is the file the test asked for, were the status a success.
        let server = try StubServer(answering: .http(status: status, body: "the contents of a file"))

        await #expect(throws: error) {
            try await server.makeClient().data(from: server.sampleFileURL)
        }
    }
}

// MARK: - Failed responses

extension DefaultNetworkClientTests {
    /// A failed response, and the error it is expected to become.
    struct FailedResponse: Sendable, CustomTestStringConvertible {
        let testDescription: String
        let status: Int
        let body: String
        let error: NetworkError

        static let all = [
            // The body the API answers with to a key it does not know.
            FailedResponse(
                testDescription: "401 with an error of the API",
                status: 401,
                body: #"{"errors":[{"message":"No matching authorization key found.","code":"general.auth_key_not_found"}]}"#,
                error: .unauthorized(
                    statusCode: 401,
                    errors: [APIError(code: "general.auth_key_not_found", message: "No matching authorization key found.")]
                )
            ),
            // The example the documentation of the API gives for a 400.
            FailedResponse(
                testDescription: "400 with an error of the API",
                status: 400,
                body: #"{"errors":[{"code":"general.limit_out_of_range","message":"Limit must be an integer between 1 and 500."}]}"#,
                error: .unexpectedStatus(
                    statusCode: 400,
                    errors: [APIError(code: "general.limit_out_of_range", message: "Limit must be an integer between 1 and 500.")]
                )
            ),
            FailedResponse(
                testDescription: "several errors",
                status: 401,
                body: """
                {"errors": [
                    {"message": "Authorization key required.", "code": "general.auth_key_missing"},
                    {"message": "No matching authorization key found.", "code": "general.auth_key_not_found"}
                ]}
                """,
                error: .unauthorized(
                    statusCode: 401,
                    errors: [
                        APIError(code: "general.auth_key_missing", message: "Authorization key required."),
                        APIError(code: "general.auth_key_not_found", message: "No matching authorization key found."),
                    ]
                )
            ),
            // The reference of the API also shows errors without a code.
            FailedResponse(
                testDescription: "an error without a code",
                status: 400,
                body: #"{"errors":[{"message":"Limit must be an integer between 1 and 100."}]}"#,
                error: .unexpectedStatus(
                    statusCode: 400,
                    errors: [APIError(code: nil, message: "Limit must be an integer between 1 and 100.")]
                )
            ),
            FailedResponse(
                testDescription: "JSON that is not the envelope of the API",
                status: 404,
                body: #"{"message": "Not Found"}"#,
                error: .unexpectedStatus(statusCode: 404, errors: [])
            ),
            // What a server in front of the API answers with, such as the one
            // that enforces the rate limit.
            FailedResponse(
                testDescription: "a body that is not JSON",
                status: 503,
                body: "<html><body>Service Unavailable</body></html>",
                error: .unexpectedStatus(statusCode: 503, errors: [])
            ),
            FailedResponse(
                testDescription: "429 with a body that is not JSON",
                status: 429,
                body: "<html><body>Too Many Requests</body></html>",
                error: .tooManyRequests
            ),
        ]
    }
}
