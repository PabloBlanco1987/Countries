import CountriesDomain
@testable import CountriesPresentation
import Foundation
import Testing
import UIKit

/// Every test fixes the locale. The view model writes numbers the way the
/// device does, and the tests must say the same on any device.
@Suite("CountryDetailViewModel")
@MainActor
struct CountryDetailViewModelTests {
    private typealias Field = CountryDetailViewModel.Field

    private static let unitedStates = Locale(identifier: "en_US")

    /// An address like the ones the API gives for the images of its flags.
    private static let mexicanFlagURL = URL(string: "https://flags.restcountries.com/v5/w640/mx.png")!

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

        let viewModel = makeViewModel(for: mexico)

        #expect(viewModel.name == "Mexico")
        #expect(viewModel.officialName == "United Mexican States")
        #expect(viewModel.region == "Americas")
        #expect(viewModel.subregion == "North America")
        #expect(viewModel.fields == [
            Field(title: .capital, value: "Mexico City"),
            Field(title: .population, value: "131,231,919"),
            Field(title: .language, value: "Spanish"),
        ])
    }

    @Test("Shows nothing but the name of a country that has nothing else")
    func showsOnlyTheNameOfACountryWithNothingElse() {
        let viewModel = makeViewModel(for: Country(id: "atlantis", name: "Atlantis"))

        #expect(viewModel.name == "Atlantis")
        #expect(viewModel.flag == .missing)
        #expect(viewModel.officialName == nil)
        #expect(viewModel.region == nil)
        #expect(viewModel.subregion == nil)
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

        let viewModel = makeViewModel(for: islands)

        #expect(viewModel.region == "Americas")
        #expect(viewModel.subregion == "North America")
        #expect(viewModel.fields == [
            Field(title: .population, value: "300"),
            Field(title: .language, value: "English"),
        ])
    }

    // MARK: - The official name

    @Test("Leaves out an official name that is the same as the name")
    func leavesOutAnOfficialNameThatRepeatsTheName() {
        let viewModel = makeViewModel(
            for: Country(id: "uae", name: "United Arab Emirates", officialName: "United Arab Emirates")
        )

        #expect(viewModel.officialName == nil)
    }

    // MARK: - The region and the subregion

    @Test("Shows the region and the subregion on their own, and not among the facts")
    func showsTheRegionAndTheSubregionOnTheirOwn() {
        let norway = Country(id: "norway", name: "Norway", region: "Europe", subregion: "Northern Europe")

        let viewModel = makeViewModel(for: norway)

        #expect(viewModel.region == "Europe")
        #expect(viewModel.subregion == "Northern Europe")
        #expect(viewModel.fields.isEmpty)
    }

    // MARK: - Capitals and languages

    @Test("Lists several capitals separated by commas, under a title in the plural")
    func listsSeveralCapitals() {
        let southAfrica = Country(
            id: "south-africa",
            name: "South Africa",
            capitals: ["Pretoria", "Bloemfontein", "Cape Town"]
        )

        let viewModel = makeViewModel(for: southAfrica)

        #expect(viewModel.fields == [Field(title: .capitals, value: "Pretoria, Bloemfontein, Cape Town")])
    }

    @Test("Lists several languages separated by commas, under a title in the plural")
    func listsSeveralLanguages() {
        let tanzania = Country(id: "tanzania", name: "Tanzania", languages: ["English", "Swahili"])

        let viewModel = makeViewModel(for: tanzania)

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

        let viewModel = makeViewModel(for: unitedKingdom, locale: Locale(identifier: localeIdentifier))

        #expect(viewModel.fields == [Field(title: .population, value: population)])
    }

    @Test("Shows a population of zero, which is a number like any other")
    func showsAPopulationOfZero() {
        let viewModel = makeViewModel(for: Country(id: "bouvet", name: "Bouvet Island", population: 0))

        #expect(viewModel.fields == [Field(title: .population, value: "0")])
    }

    // MARK: - The flag

    @Test("Waits for the image of a country that has one, and asks for nothing until the screen appears")
    func waitsForTheImageOfTheFlag() async {
        let repository = StubFlagImageRepository()

        let viewModel = makeViewModel(for: Self.mexico(), flagImages: repository)

        #expect(viewModel.flag == .loading)
        let requestedURLs = await repository.requestedURLs
        #expect(requestedURLs.isEmpty)
    }

    @Test("Shows the image of the flag, downloaded from the address the country gives")
    func showsTheImageOfTheFlag() async throws {
        let repository = StubFlagImageRepository(answering: .success(Self.pngImage(width: 3, height: 2)))
        let viewModel = makeViewModel(for: Self.mexico(), flagImages: repository)

        await viewModel.loadFlagImage()

        let image = try #require(viewModel.flag.image, "The flag is not an image: \(viewModel.flag)")
        #expect(image.width == 3)
        #expect(image.height == 2)
        let requestedURLs = await repository.requestedURLs
        #expect(requestedURLs == [Self.mexicanFlagURL])
    }

    @Test(
        "Shows the emoji instead of an image that cannot be had, whatever the reason",
        arguments: [
            Result<Data, any Error>.failure(FlagImageError.unavailable),
            // An error the repository does not promise is still no image.
            .failure(URLError(.badServerResponse)),
            // A file that is not an image is no image either.
            .success(Data("<Error><Code>AccessDenied</Code></Error>".utf8)),
            .success(Data()),
        ]
    )
    func showsTheEmojiInsteadOfAnImageThatCannotBeHad(answer: Result<Data, any Error>) async {
        let repository = StubFlagImageRepository(answering: answer)
        let viewModel = makeViewModel(for: Self.mexico(), flagImages: repository)

        await viewModel.loadFlagImage()

        #expect(viewModel.flag == .emoji("🇲🇽"))
    }

    @Test("Shows the emoji from the start for a country without an image, and never asks for one")
    func showsTheEmojiOfACountryWithoutAnImage() async {
        let repository = StubFlagImageRepository()
        let viewModel = makeViewModel(for: Country(id: "mexico", name: "Mexico", flagEmoji: "🇲🇽"), flagImages: repository)
        let flagBeforeLoading = viewModel.flag

        await viewModel.loadFlagImage()

        #expect(flagBeforeLoading == .emoji("🇲🇽"))
        #expect(viewModel.flag == .emoji("🇲🇽"))
        let requestedURLs = await repository.requestedURLs
        #expect(requestedURLs.isEmpty)
    }

    @Test("Shows no flag when the image cannot be had and the country has no emoji either")
    func showsNoFlagWithoutImageOrEmoji() async {
        let repository = StubFlagImageRepository(answering: .failure(FlagImageError.unavailable))
        let viewModel = makeViewModel(for: Self.mexico(flagEmoji: nil), flagImages: repository)

        await viewModel.loadFlagImage()

        #expect(viewModel.flag == .missing)
    }

    @Test("A cancelled request is not a failure: the flag keeps waiting, and asking again brings the image")
    func keepsWaitingAfterACancelledRequest() async throws {
        let repository = StubFlagImageRepository(
            answering: .failure(CancellationError()), .success(Self.pngImage(width: 3, height: 2))
        )
        let viewModel = makeViewModel(for: Self.mexico(), flagImages: repository)

        await viewModel.loadFlagImage()
        let flagAfterTheCancelledRequest = viewModel.flag
        await viewModel.loadFlagImage()

        #expect(flagAfterTheCancelledRequest == .loading)
        #expect(viewModel.flag.image != nil)
    }

    @Test(
        "Asks for the image once: with the flag settled, asking again requests nothing",
        arguments: [
            Result<Data, any Error>.success(pngImage(width: 3, height: 2)),
            .failure(FlagImageError.unavailable),
        ]
    )
    func asksForTheImageOnce(answer: Result<Data, any Error>) async {
        // The repository has a single answer: a second request would fail the test.
        let repository = StubFlagImageRepository(answering: answer)
        let viewModel = makeViewModel(for: Self.mexico(), flagImages: repository)

        await viewModel.loadFlagImage()
        let settledFlag = viewModel.flag
        await viewModel.loadFlagImage()

        #expect(viewModel.flag == settledFlag)
        let requestedURLs = await repository.requestedURLs
        #expect(requestedURLs == [Self.mexicanFlagURL])
    }
}

// MARK: - Helpers

extension CountryDetailViewModelTests {
    /// A view model for `country` that writes numbers as `locale` does, and
    /// gets the image of the flag from `repository`. By default the repository
    /// has no answers, so a test that is not about the flag fails if the view
    /// model asks for it.
    private func makeViewModel(
        for country: Country,
        flagImages repository: StubFlagImageRepository = StubFlagImageRepository(),
        locale: Locale = unitedStates
    ) -> CountryDetailViewModel {
        CountryDetailViewModel(country: country, flagImageRepository: repository, locale: locale)
    }

    /// Mexico, with the image of its flag at `mexicanFlagURL`.
    private static func mexico(flagEmoji: String? = "🇲🇽") -> Country {
        Country(id: "mexico", name: "Mexico", flagEmoji: flagEmoji, flagImageURL: mexicanFlagURL)
    }

    /// The file of a PNG image of `width` by `height` pixels.
    ///
    /// It is not isolated to the main actor, unlike the rest of the suite: the
    /// arguments of a test are worked out before the test runs, off any actor.
    private nonisolated static func pngImage(width: Int, height: Int) -> Data {
        // One pixel per point, whatever the screen of the device.
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let size = CGSize(width: width, height: height)

        return UIGraphicsImageRenderer(size: size, format: format).pngData { context in
            UIColor.red.setFill()
            context.fill(CGRect(origin: .zero, size: size))
        }
    }
}

private extension CountryDetailViewModel.Flag {
    /// The image, when the flag is one.
    var image: CGImage? {
        if case let .image(image) = self { image } else { nil }
    }
}
