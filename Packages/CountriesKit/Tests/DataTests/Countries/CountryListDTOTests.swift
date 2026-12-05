@testable import CountriesData
import CountriesDomain
import Foundation
import Testing

/// What the app reads in the answers of the API. The models of the API and
/// their translation into countries of the domain are tested together and from
/// the JSON, because the JSON is what the API promises.
@Suite("Reading the answers of the API")
struct CountryListDTOTests {
    // MARK: - Real answers

    @Test("Reads the countries of a real answer, in the order of the API")
    func readsTheCountriesOfARealAnswer() throws {
        let countries = try readCountries(in: Fixture.searchUnited.data())

        #expect(countries.map(\.name) == [
            "Mexico",
            "Tanzania",
            "United Arab Emirates",
            "United Kingdom",
            "United States",
            "United States Minor Outlying Islands",
            "United States Virgin Islands",
        ])
    }

    @Test("Reads every field the app shows of a real country")
    func readsEveryFieldOfARealCountry() throws {
        let countries = try readCountries(in: Fixture.searchUnited.data())

        let tanzania = countries.first { $0.name == "Tanzania" }
        #expect(tanzania == Country(
            id: "54dfaa56-3bfa-4982-9bc9-06e96272d3d9",
            name: "Tanzania",
            officialName: "United Republic of Tanzania",
            flagEmoji: "🇹🇿",
            flagImageURL: URL(string: "https://flags.restcountries.com/v5/w640/tz.png"),
            capitals: ["Dodoma"],
            region: "Africa",
            subregion: "Eastern Africa",
            population: 70_038_850,
            languages: ["English", "Swahili"]
        ))
    }

    @Test("Reads a real country that has no capital")
    func readsARealCountryWithoutCapital() throws {
        let countries = try readCountries(in: Fixture.searchUnited.data())

        let islands = try #require(countries.first { $0.name == "United States Minor Outlying Islands" })
        #expect(islands.capitals.isEmpty)
        #expect(islands.population == 300)
    }

    @Test("Reads a complete real country, ignoring the many fields the app does not show")
    func readsACompleteRealCountry() throws {
        let countries = try readCountries(in: Fixture.searchSaoTomeFull.data())

        #expect(countries == [
            Country(
                id: "b9695c9f-12fb-449d-ba0e-2314ac02dd1b",
                name: "São Tomé and Príncipe",
                officialName: "Democratic Republic of São Tomé and Príncipe",
                flagEmoji: "🇸🇹",
                flagImageURL: URL(string: "https://flags.restcountries.com/v5/w640/st.png"),
                capitals: ["São Tomé"],
                region: "Africa",
                subregion: "Middle Africa",
                population: 220_372,
                languages: ["Portuguese"]
            ),
        ])
    }

    @Test("Reads the real answer to a search without matches as an empty list")
    func readsARealAnswerWithoutMatches() throws {
        let countries = try readCountries(in: Fixture.searchNoResults.data())

        #expect(countries.isEmpty)
    }

    @Test("Does not take the real answer to an invalid key for a list of countries")
    func rejectsARealError() throws {
        let body = try Fixture.errorInvalidKey.data()

        #expect(throws: DecodingError.self) {
            try readCountries(in: body)
        }
    }

    // MARK: - Fields

    @Test("Needs nothing of a country but its identifier and its name")
    func needsOnlyTheIdentifierAndTheName() throws {
        let countries = try readCountries(in: list(#"{"uuid": "es", "names": {"common": "Spain"}}"#))

        #expect(countries == [Country(id: "es", name: "Spain")])
    }

    @Test("Reads a field that is null as a missing one")
    func readsANullFieldAsMissing() throws {
        let countries = try readCountries(in: list("""
        {
            "uuid": "es",
            "names": {"common": "Spain", "official": null},
            "flag": null,
            "capitals": null,
            "region": null,
            "subregion": null,
            "population": null,
            "languages": null
        }
        """))

        #expect(countries == [Country(id: "es", name: "Spain")])
    }

    @Test("Reads a text that is empty as a missing one, which is how the API writes a text it has no value for")
    func readsAnEmptyTextAsMissing() throws {
        let countries = try readCountries(in: list("""
        {
            "uuid": "es",
            "names": {"common": "Spain", "official": ""},
            "flag": {"emoji": "", "url_png": ""},
            "capitals": [{"name": ""}],
            "region": "",
            "subregion": "",
            "languages": [{"name": ""}]
        }
        """))

        #expect(countries == [Country(id: "es", name: "Spain")])
    }

    @Test("Lists the names of the capitals and of the languages in the order of the API, skipping the ones without a name")
    func listsTheNamesOfCapitalsAndLanguages() throws {
        let countries = try readCountries(in: list("""
        {
            "uuid": "za",
            "names": {"common": "South Africa"},
            "capitals": [{"name": "Pretoria"}, {"name": "Cape Town"}, {}, {"name": "Bloemfontein"}],
            "languages": [{"name": "Zulu"}, {"name": null}, {"name": "Afrikaans"}]
        }
        """))

        let southAfrica = try #require(countries.first)
        #expect(southAfrica.capitals == ["Pretoria", "Cape Town", "Bloemfontein"])
        #expect(southAfrica.languages == ["Zulu", "Afrikaans"])
    }

    // MARK: - Countries the app cannot use

    @Test(
        "Leaves out a country without an identifier or a name, and keeps the rest of the list",
        arguments: [
            #"{"names": {"common": "Spain"}}"#,
            #"{"uuid": null, "names": {"common": "Spain"}}"#,
            #"{"uuid": "", "names": {"common": "Spain"}}"#,
            #"{"uuid": "es"}"#,
            #"{"uuid": "es", "names": null}"#,
            #"{"uuid": "es", "names": {}}"#,
            #"{"uuid": "es", "names": {"common": ""}}"#,
            #"{"uuid": "es", "names": {"official": "Kingdom of Spain"}}"#,
            #"{}"#,
        ]
    )
    func leavesOutACountryWithoutIdentifierOrName(country: String) throws {
        let countries = try readCountries(in: list(country, #"{"uuid": "pt", "names": {"common": "Portugal"}}"#))

        #expect(countries == [Country(id: "pt", name: "Portugal")])
    }

    @Test(
        "Leaves out a country that is not what the schema of the API describes, and keeps the rest of the list",
        arguments: [
            // Not an object.
            "null",
            "34",
            #""Spain""#,
            "[]",
            // An object with a field of another type.
            #"{"uuid": 34, "names": {"common": "Spain"}}"#,
            #"{"uuid": "es", "names": "Spain"}"#,
            #"{"uuid": "es", "names": {"common": "Spain"}, "flag": "🇪🇸"}"#,
            #"{"uuid": "es", "names": {"common": "Spain"}, "capitals": ["Madrid"]}"#,
            #"{"uuid": "es", "names": {"common": "Spain"}, "population": "47 million"}"#,
            #"{"uuid": "es", "names": {"common": "Spain"}, "population": 47.5}"#,
        ]
    )
    func leavesOutACountryItCannotRead(country: String) throws {
        let countries = try readCountries(in: list(country, #"{"uuid": "pt", "names": {"common": "Portugal"}}"#))

        #expect(countries == [Country(id: "pt", name: "Portugal")])
    }

    // MARK: - Bodies that are not a list

    @Test(
        "Rejects a body that is not a list of countries, rather than read it as an empty one",
        arguments: [
            "",
            "not JSON",
            "{}",
            "[]",
            #"{"objects": []}"#,
            #"{"data": null}"#,
            #"{"data": []}"#,
            #"{"data": {}}"#,
            #"{"data": {"objects": null}}"#,
            #"{"data": {"objects": {}}}"#,
        ]
    )
    func rejectsABodyThatIsNotAList(body: String) {
        #expect(throws: DecodingError.self) {
            try readCountries(in: body)
        }
    }
}

// MARK: - Helpers

extension CountryListDTOTests {
    /// The countries the app reads in `body`, the body of an answer of the API.
    private func readCountries(in body: Data) throws -> [Country] {
        try JSONDecoder().decode(CountryListDTO.self, from: body).countries
    }

    private func readCountries(in body: String) throws -> [Country] {
        try readCountries(in: Data(body.utf8))
    }

    /// The body of an answer of the API that lists `countries`, each of them
    /// written as JSON.
    private func list(_ countries: String...) -> String {
        #"{"data": {"objects": [\#(countries.joined(separator: ", "))]}}"#
    }
}
