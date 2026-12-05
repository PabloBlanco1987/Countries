import Foundation

/// The source of the images of flags, as the domain needs it.
///
/// Like ``CountryRepository``, the domain owns this contract and the data
/// layer implements it, so whoever shows a flag never learns whether its image
/// comes from the network or from a cache.
///
/// It is a contract of its own because it serves someone else. A search needs
/// no images, and the screen that shows a flag makes no searches: each of them
/// depends only on what it uses, and so does the double a test writes for it.
///
/// No use case stands between this contract and the screen. A use case holds a
/// rule of the app, such as the order of the results of a search, and getting
/// an image has none: it would only pass the call on.
public protocol FlagImageRepository: Sendable {
    /// Returns the image at `url`, as the contents of its file. Turning them
    /// into something a screen can draw is up to whoever shows the image.
    ///
    /// - Parameter url: Where the image is, as ``Country/flagImageURL`` says.
    /// - Throws: ``FlagImageError`` when the image cannot be had, or
    ///   `CancellationError` when the calling task is cancelled.
    func flagImage(at url: URL) async throws -> Data
}
