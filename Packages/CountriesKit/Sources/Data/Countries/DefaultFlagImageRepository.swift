import CountriesDomain
import Foundation

/// The ``FlagImageRepository`` of the app. It downloads the image of a flag
/// and remembers it for a few minutes, the way ``DefaultCountryRepository``
/// remembers the answer to a search.
///
/// A request for an image looks in the cache first, and an entry that is still
/// valid answers it without touching the network. Otherwise the image is
/// downloaded, and it replaces whatever the cache held for its address.
///
/// The key is the address of the image, and an entry is the file as it
/// arrived, which for a flag is a few tens of kilobytes at most. There are
/// never more entries than flags the user has looked at.
///
/// An image expires like a search does, although a flag hardly ever changes.
/// The app has one rule for everything it remembers, rather than one for each
/// kind of request.
///
/// Only images are remembered. An error or a cancellation is the lack of one,
/// and remembering it would keep the next request from trying again.
///
/// The download goes through the network client of the app, like every other
/// request. The session behind it keeps no cache of its own, so this is the
/// only place an image is remembered in.
///
/// It is a class for the same reasons as ``DefaultCountryRepository``: it
/// stands for something shared, the cache, which the app creates once with the
/// repository, and nothing in it changes after `init`.
public final class DefaultFlagImageRepository: FlagImageRepository {
    private let networkClient: any NetworkClient
    private let cache: TTLCache<URL, Data>

    /// Creates the repository of the app, with a cache of its own.
    public convenience init(networkClient: any NetworkClient) {
        self.init(networkClient: networkClient, cache: TTLCache())
    }

    /// Creates a repository that remembers its images in `cache`. Tests use it
    /// to give the repository a cache whose clock they control.
    init(networkClient: any NetworkClient, cache: TTLCache<URL, Data>) {
        self.networkClient = networkClient
        self.cache = cache
    }

    public func flagImage(at url: URL) async throws -> Data {
        if let cached = await cache.value(for: url) {
            return cached
        }

        let image = try await downloadImage(at: url)

        // As with a search, nothing checks here whether the request was
        // cancelled in the meantime. An image that has arrived is the image of
        // its address, whoever stopped waiting for it.
        await cache.store(image, for: url)
        return image
    }

    /// Downloads the image at `url`, and translates a failure of the network
    /// into the error of the domain.
    private func downloadImage(at url: URL) async throws -> Data {
        do {
            return try await networkClient.data(from: url)
        } catch is NetworkError {
            // Every failure means the same here: there is no image to show.
            // `CancellationError` is not caught, so that a cancelled request
            // reaches the caller as what it is.
            throw FlagImageError.unavailable
        }
    }
}
