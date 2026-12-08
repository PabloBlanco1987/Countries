/// The reasons a country search can fail, told apart by what the user can do
/// about each one.
///
/// The cases describe the situation in the app's own terms, not in those of
/// HTTP: the data layer translates status codes and transport failures into
/// them, so nothing above it depends on how countries are fetched.
///
/// A search without matches is not a failure. It succeeds with an empty list.
public enum CountrySearchError: Error, Equatable, Sendable {
    /// The device is offline or cannot reach the service. Searching again once
    /// the connection is back can succeed.
    case noConnection

    /// The service received more searches than it accepts in a period of time.
    /// Waiting before searching again helps.
    case tooManyRequests

    /// The service rejected the app's credentials: the API key is missing or
    /// not valid. Searching again cannot fix it; the configuration of the app
    /// has to change.
    case unauthorized

    /// The service failed or answered something the app cannot understand. It
    /// is also the fallback for any failure without a case of its own.
    case serviceUnavailable
}
