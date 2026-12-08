/// The source of countries, as the domain needs it.
///
/// The domain owns this contract and the data layer implements it. Use cases
/// therefore never learn whether a result comes from the network or from a
/// cache, and tests can replace the source with one written by hand.
public protocol CountryRepository: Sendable {
    /// Returns the countries that match `query`, in no particular order. An
    /// empty array means that nothing matches; it is not an error.
    ///
    /// - Throws: ``CountrySearchError`` when the search fails, or
    ///   `CancellationError` when the calling task is cancelled. The function
    ///   uses untyped `throws` on purpose: `throws(CountrySearchError)` would
    ///   leave no room for `CancellationError`, which is how Swift concurrency
    ///   reports a cancelled task.
    func countries(matching query: SearchQuery) async throws -> [Country]
}
