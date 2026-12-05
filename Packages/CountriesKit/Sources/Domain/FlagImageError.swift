/// The failure of getting the image of a flag.
///
/// It has a single case because the app does a single thing about it: show the
/// country without the image. The failures of a search are told apart by what
/// the user can do about each one (``CountrySearchError``). Here there is
/// nothing for the user to do, and so nothing to tell apart.
public enum FlagImageError: Error, Equatable, Sendable {
    /// The image could not be had, whatever the reason: the device is offline,
    /// the image does not exist or its server failed.
    case unavailable
}
