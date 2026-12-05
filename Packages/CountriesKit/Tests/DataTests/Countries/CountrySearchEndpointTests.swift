@testable import CountriesData
import CountriesDomain
import Foundation
import Testing

/// An endpoint only describes a request, so these tests send it through the
/// client of the app and look at the URL that reaches the server.
@Suite("Endpoint for searching countries")
struct CountrySearchEndpointTests {
    @Test("Searches by name, for a page of a hundred countries with only the fields the app shows")
    func describesTheSearchOfTheApp() async throws {
        let server = try StubServer(answering: .http(status: 200, body: Fixture.searchUnited.text()))
        let query = try #require(SearchQuery("united"))

        _ = try await server.makeClient().send(.countries(matching: query))

        // This is the request that recorded the fixture, except for the host
        // and for the `pretty` that makes the recording readable.
        let request = try server.receivedRequest()
        #expect(
            request.url?.absoluteString
                == "\(server.baseURL.absoluteString)/name?q=united&limit=100&response_fields="
                + "uuid,names.common,names.official,flag.emoji,flag.url_png,capitals.name,region,subregion,population,languages.name"
        )
    }

    @Test("Sends the text of the query as it was normalized, encoded for a URL")
    func sendsTheNormalizedTextOfTheQuery() async throws {
        let server = try StubServer(answering: .http(status: 200, body: Fixture.searchSaoTomeFull.text()))
        let query = try #require(SearchQuery("  São   Tomé "))

        _ = try await server.makeClient().send(.countries(matching: query))

        // The same encoding that recorded the fixture: the API finds the
        // country with it.
        let request = try server.receivedRequest()
        let url = try #require(request.url?.absoluteString)
        #expect(url.hasPrefix("\(server.baseURL.absoluteString)/name?q=s%C3%A3o%20tom%C3%A9&limit=100&"))
    }
}
