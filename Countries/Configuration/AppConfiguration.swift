import CountriesData
import Foundation

/// Build-time configuration of the app.
///
/// Values travel from `Config/Countries.xcconfig`, which optionally includes the
/// git-ignored `Config/Secrets.xcconfig`, into `Config/Info.plist`, and are read
/// back here at launch. Nothing secret is hard-coded in the sources.
struct AppConfiguration: Equatable, Sendable {
    let apiKey: APIKey
}

extension AppConfiguration {
    enum LoadingError: Error, Equatable {
        /// `REST_COUNTRIES_API_KEY` is empty: `Config/Secrets.xcconfig` is missing or holds no key.
        case missingAPIKey
    }

    /// The Info.plist entry that carries the REST Countries API key.
    static let apiKeyInfoKey = "RESTCountriesAPIKey"

    /// Reads the configuration embedded in the Info.plist of `bundle`.
    static func load(from bundle: Bundle = .main) throws(LoadingError) -> AppConfiguration {
        try AppConfiguration(infoDictionary: bundle.infoDictionary ?? [:])
    }

    init(infoDictionary: [String: Any]) throws(LoadingError) {
        guard
            let rawValue = infoDictionary[Self.apiKeyInfoKey] as? String,
            let apiKey = APIKey(rawValue)
        else {
            throw .missingAPIKey
        }
        self.apiKey = apiKey
    }
}
