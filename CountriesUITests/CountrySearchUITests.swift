import XCTest

/// The journey the app exists for, from end to end: searching, the results,
/// the detail of one of them and the way back.
///
/// The app gets its countries and the images of their flags from its
/// `UITestCountryRepository`, not from the network, so the test finds the same
/// on every machine, needs no API key and spends none of its quota. Everything
/// else is the app as it ships.
final class CountrySearchUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testSearchingOpeningACountryAndComingBack() throws {
        let app = XCUIApplication()
        // The value of `UITestCountryRepository.launchArgument`. The test runs
        // in a process of its own and cannot read it from the app.
        app.launchArguments = ["--ui-test-countries"]
        app.launch()

        // Searching, and its results.
        let searchField = app.searchFields.firstMatch
        XCTAssertTrue(searchField.waitForExistence(timeout: 10), "The search field is not on screen")
        searchField.tap()
        searchField.typeText("united")

        // A row is a button whose label joins every text in it: the flag, the
        // name and where the country is. The test finds it by the name alone.
        let unitedKingdom = result(named: "United Kingdom", in: app)
        let unitedStates = result(named: "United States", in: app)
        XCTAssertTrue(unitedKingdom.waitForExistence(timeout: 10), "The search shows no results")
        XCTAssertTrue(unitedStates.exists, "The search does not show every result")

        // The detail of one of them. The population is left out of the
        // comparison: how it is written depends on the region of the device.
        unitedKingdom.tap()

        let officialNameText = "United Kingdom of Great Britain and Northern Ireland"
        let officialName = app.staticTexts[officialNameText]
        XCTAssertTrue(officialName.waitForExistence(timeout: 10), "The detail is not on screen")
        for text in ["Capital", "London", "Europe", "Northern Europe", "Population", "Language", "English"] {
            XCTAssertTrue(app.staticTexts[text].exists, "The detail does not show \"\(text)\"")
        }

        // The flag is the one image of the detail, which scrolls: the symbols
        // of the facts go with their titles, and are not images of their own.
        // The detail asks for the flag when it appears, so it may take a
        // moment to be there.
        let flag = app.scrollViews.images.firstMatch
        XCTAssertTrue(flag.waitForExistence(timeout: 10), "The detail does not show the image of the flag")

        // The way back, with the only button of the navigation bar. The text
        // of the search and its results are as they were.
        app.navigationBars.buttons.firstMatch.tap()

        XCTAssertTrue(officialName.waitForNonExistence(timeout: 10), "The detail is still on screen")
        XCTAssertTrue(unitedKingdom.exists, "The results are gone after coming back")
        XCTAssertTrue(unitedStates.exists, "The results are gone after coming back")
        XCTAssertEqual(searchField.value as? String, "united")
    }

    /// The row of the results that shows the country called `name`.
    @MainActor
    private func result(named name: String, in app: XCUIApplication) -> XCUIElement {
        app.buttons.containing(NSPredicate(format: "label == %@", name)).firstMatch
    }
}
