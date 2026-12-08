import CountriesDomain
import Testing

@Suite("SearchQuery")
struct SearchQueryTests {
    @Test(
        "Trims the text, collapses inner whitespace and lowercases it",
        arguments: [
            ("spain", "spain"),
            ("  Spain \n", "spain"),
            ("United   States", "united states"),
            ("\tNEW\u{A0}Zealand ", "new zealand"),
        ]
    )
    func normalizesTheText(text: String, expected: String) throws {
        let query = try #require(SearchQuery(text))

        #expect(query.value == expected)
    }

    @Test(
        "Rejects text shorter than the minimum length once normalized",
        arguments: ["", " ", " \n\t ", "a", "  a  "]
    )
    func rejectsTextThatIsTooShort(text: String) {
        #expect(SearchQuery(text) == nil)
    }

    @Test("Accepts text of exactly the minimum length")
    func acceptsTextOfTheMinimumLength() {
        #expect(SearchQuery.minimumLength == 2)
        #expect(SearchQuery("es")?.value == "es")
    }

    @Test("Measures the length in characters, not in bytes or unicode scalars")
    func measuresTheLengthInCharacters() {
        // One character each, although none of them fits in one byte and the
        // last two take more than one unicode scalar.
        #expect(SearchQuery("é") == nil)
        #expect(SearchQuery("e\u{301}") == nil)
        #expect(SearchQuery("🇪🇸") == nil)

        // Two characters.
        #expect(SearchQuery("日本") != nil)
    }

    @Test("Letter case and extra whitespace do not change which search it is")
    func ignoresLetterCaseAndWhitespaceForIdentity() throws {
        let query = try #require(SearchQuery("costa rica"))
        let sameSearch = try #require(SearchQuery("  Costa   RICA "))

        #expect(sameSearch == query)
        #expect(sameSearch.hashValue == query.hashValue)
    }

    @Test("Diacritics are kept, and they do change which search it is")
    func keepsDiacritics() throws {
        let accented = try #require(SearchQuery("São Tomé"))
        let unaccented = try #require(SearchQuery("Sao Tome"))

        #expect(accented.value == "são tomé")
        #expect(accented != unaccented)
    }

    @Test("Stores accented characters composed, whichever way they were typed")
    func composesAccentedCharacters() throws {
        // "é" can be one unicode scalar, or "e" followed by a combining accent.
        let composed = try #require(SearchQuery("r\u{E9}union"))
        let decomposed = try #require(SearchQuery("re\u{301}union"))

        // `==` treats both spellings as equal, so the scalars are compared instead.
        let expectedScalars = Array("r\u{E9}union".unicodeScalars)
        #expect(Array(composed.value.unicodeScalars) == expectedScalars)
        #expect(Array(decomposed.value.unicodeScalars) == expectedScalars)
    }
}
