import CountriesData
import Foundation

/// A model for the tests to ask for. The network layer decodes any `Decodable`,
/// so the tests do not need the models of the API.
struct Sample: Decodable, Equatable, Sendable {
    let name: String
}

extension Endpoint where Response == Sample {
    /// An endpoint without parameters, for the tests that do not look at the URL.
    static var sample: Endpoint { Endpoint(path: "name") }
}

extension StubServer.Answer {
    /// A successful answer that decodes into a `Sample`.
    static let sample = http(status: 200, body: #"{"name": "Spain"}"#)
}

extension StubServer {
    /// The address of a file on the server, for the tests that download one
    /// and do not look at where from.
    var sampleFileURL: URL { baseURL.appending(path: "flag.png") }
}
