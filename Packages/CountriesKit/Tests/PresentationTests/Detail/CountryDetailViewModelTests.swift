import CountriesDomain
@testable import CountriesPresentation
import Foundation
import Testing

/// Every test fixes the locale. The view model writes numbers the way the
/// device does, and the tests must say the same on any device.
@Suite("CountryDetailViewModel")
struct CountryDetailViewModelTests {
    private typealias Field = CountryDetailViewModel.Field

    private static let unitedStates = Locale(identifier: "en_US")

    // MARK: - What the screen shows

    @Test("Shows everything a country has, in a fixed order")
    func showsEverythingACountryHas() {
        let mexico = Country(
            id: "mexico",
            name: "Mexico",
            officialName: "United Mexican States",
            flagEmoji: "🇲🇽",
            capitals: ["Mexico City"],
            region: "Americas",
            subregion: "North America",
            population: 131_231_919,
            languages: ["Spanish"]
        )

        let viewModel = CountryDetailViewModel(country: mexico, locale: Self.unitedStates)

        #expect(viewModel.flag == "🇲🇽")
        #expect(viewModel.name == "Mexico")
        #expect(viewModel.officialName == "United Mexican States")
        #expect(viewModel.fields == [
            Field(title: .capital, value: "Mexico City"),
            Field(title: .region, value: "Americas"),
            Field(title: .subregion, value: "North America"),
            Field(title: .population, value: "131,231,919"),
            Field(title: .language, value: "Spanish"),
        ])
    }

    @Test("Shows nothing but the name of a country that has nothing else")
    func showsOnlyTheNameOfACountryWithNothingElse() {
        let viewModel = CountryDetailViewModel(
            country: Country(id: "atlantis", name: "Atlantis"),
            locale: Self.unitedStates
        )

        #expect(viewModel.name == "Atlantis")
        #expect(viewModel.flag == nil)
        #expect(viewModel.officialName == nil)
        #expect(viewModel.fields.isEmpty)
    }

    @Test("Leaves out what a country lacks, and keeps the rest")
    func leavesOutWhatACountryLacks() {
        // The United States Minor Outlying Islands, as the API gives them:
        // without a capital.
        let islands = Country(
            id: "islands",
            name: "United States Minor Outlying Islands",
            officialName: "United States Minor Outlying Islands",
            flagEmoji: "🇺🇲",
            region: "Americas",
            subregion: "North America",
            population: 300,
            languages: ["English"]
        )

        let viewModel = CountryDetailViewModel(country: islands, locale: Self.unitedStates)

        #expect(viewModel.fields == [
            Field(title: .region, value: "Americas"),
            Field(title: .subregion, value: "North America"),
            Field(title: .population, value: "300"),
            Field(title: .language, value: "English"),
        ])
    }

    // MARK: - The official name

    @Test("Leaves out an official name that is the same as the name")
    func leavesOutAnOfficialNameThatRepeatsTheName() {
        let viewModel = CountryDetailViewModel(
            country: Country(id: "uae", name: "United Arab Emirates", officialName: "United Arab Emirates"),
            locale: Self.unitedStates
        )

        #expect(viewModel.officialName == nil)
    }

    // MARK: - Capitals and languages

    @Test("Lists several capitals separated by commas, under a title in the plural")
    func listsSeveralCapitals() {
        let southAfrica = Country(
            id: "south-africa",
            name: "South Africa",
            capitals: ["Pretoria", "Bloemfontein", "Cape Town"]
        )

        let viewModel = CountryDetailViewModel(country: southAfrica, locale: Self.unitedStates)

        #expect(viewModel.fields == [Field(title: .capitals, value: "Pretoria, Bloemfontein, Cape Town")])
    }

    @Test("Lists several languages separated by commas, under a title in the plural")
    func listsSeveralLanguages() {
        let tanzania = Country(id: "tanzania", name: "Tanzania", languages: ["English", "Swahili"])

        let viewModel = CountryDetailViewModel(country: tanzania, locale: Self.unitedStates)

        #expect(viewModel.fields == [Field(title: .languages, value: "English, Swahili")])
    }

    // MARK: - The population

    @Test(
        "Writes the population the way the region of the device writes numbers",
        arguments: [
            ("en_US", "66,912,637"),
            ("en_GB", "66,912,637"),
            ("en_ES", "66.912.637"),
            ("es_ES", "66.912.637"),
            ("en_IN", "6,69,12,637"),
        ]
    )
    func writesThePopulationForTheRegion(localeIdentifier: String, population: String) {
        let unitedKingdom = Country(id: "uk", name: "United Kingdom", population: 66_912_637)

        let viewModel = CountryDetailViewModel(country: unitedKingdom, locale: Locale(identifier: localeIdentifier))

        #expect(viewModel.fields == [Field(title: .population, value: population)])
    }

    @Test("Shows a population of zero, which is a number like any other")
    func showsAPopulationOfZero() {
        let viewModel = CountryDetailViewModel(
            country: Country(id: "bouvet", name: "Bouvet Island", population: 0),
            locale: Self.unitedStates
        )

        #expect(viewModel.fields == [Field(title: .population, value: "0")])
    }
}
