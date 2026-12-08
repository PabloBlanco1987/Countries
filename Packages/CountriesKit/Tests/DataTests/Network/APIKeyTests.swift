import CountriesData
import Testing

@Suite("APIKey")
struct APIKeyTests {
    @Test("Keeps the secret, trimming surrounding whitespace and newlines")
    func trimsSurroundingWhitespace() throws {
        let key = try #require(APIKey("  rc_test_123\n"))

        #expect(key.rawValue == "rc_test_123")
    }

    @Test("Rejects blank values", arguments: ["", " ", "\n\t "])
    func rejectsBlankValues(rawValue: String) {
        #expect(APIKey(rawValue) == nil)
    }

    @Test("Never exposes the secret in a textual representation")
    func redactsTheSecret() throws {
        let secret = "rc_test_do_not_leak"
        let key = try #require(APIKey(secret))
        var dumped = ""
        dump(key, to: &dumped)

        #expect(!"\(key)".contains(secret))
        #expect(!String(describing: key).contains(secret))
        #expect(!String(reflecting: key).contains(secret))
        #expect(!dumped.contains(secret))
    }
}
