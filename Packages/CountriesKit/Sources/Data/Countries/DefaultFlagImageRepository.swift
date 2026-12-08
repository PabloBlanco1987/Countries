import CountriesDomain
import Foundation

/// The ``FlagImageRepository`` of the app. It downloads the image of a flag
/// and remembers it for a few minutes, like ``DefaultCountryRepository`` does
/// with searches: a valid entry answers without the network, an expired one is
/// downloaded again. The key is the image URL; errors are not remembered.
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

        // Stored even if cancelled meanwhile: it has arrived and is still valid.
        await cache.store(image, for: url)
        return image
    }

    /// Downloads the image at `url`, and translates a failure of the network
    /// into the error of the domain.
    private func downloadImage(at url: URL) async throws -> Data {
        do {
            return try await networkClient.data(from: url)
        } catch is NetworkError {
            // Every failure means no image. `CancellationError` passes through.
            throw FlagImageError.unavailable
        }
    }
}
