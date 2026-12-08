import CountriesData
import Foundation
import Testing
@testable import Countries

@Suite("AppConfiguration")
struct AppConfigurationTests {
    @Test("Reads the API key from the info dictionary")
    func readsTheAPIKey() throws {
        let configuration = try AppConfiguration(
            infoDictionary: [AppConfiguration.apiKeyInfoKey: "rc_test_123"]
        )

        #expect(configuration.apiKey == APIKey("rc_test_123"))
    }

    @Test("Reports a missing API key when the entry is absent or blank", arguments: [nil, "", "  \n"] as [String?])
    func reportsMissingAPIKey(rawValue: String?) {
        let infoDictionary: [String: Any] = rawValue.map { [AppConfiguration.apiKeyInfoKey: $0] } ?? [:]

        #expect(throws: AppConfiguration.LoadingError.missingAPIKey) {
            try AppConfiguration(infoDictionary: infoDictionary)
        }
    }

    @Test("Reports a missing API key when the entry is not a string")
    func reportsMissingAPIKeyForNonStringEntry() {
        #expect(throws: AppConfiguration.LoadingError.missingAPIKey) {
            try AppConfiguration(infoDictionary: [AppConfiguration.apiKeyInfoKey: 42])
        }
    }

    /// Guards the xcconfig → Info.plist plumbing. The value itself is empty on
    /// machines without `Config/Secrets.xcconfig`, so only the entry is checked.
    @Test("The app bundle exposes the API key entry declared in Config/Info.plist")
    func appBundleExposesTheAPIKeyEntry() {
        let entry = Bundle.main.object(forInfoDictionaryKey: AppConfiguration.apiKeyInfoKey)

        #expect(entry is String)
    }
}
