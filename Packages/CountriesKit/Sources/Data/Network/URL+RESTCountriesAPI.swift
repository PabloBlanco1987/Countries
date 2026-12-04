import Foundation

extension URL {
    /// The root of version 5 of the REST Countries API, the one every endpoint
    /// of the app is relative to.
    ///
    /// The version is part of the URL. The API publishes breaking changes under
    /// a new version and keeps serving the old ones, so the models of this
    /// module stay valid for as long as this URL does.
    ///
    /// The literal is a valid URL, hence the forced unwrap.
    public static let restCountriesAPI = URL(string: "https://api.restcountries.com/countries/v5")!
}
