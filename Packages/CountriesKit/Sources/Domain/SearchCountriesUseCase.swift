import Foundation

/// Searches countries by name and returns them with the most relevant first.
///
/// The repository only finds the countries. The order in which the user sees
/// them, and that a search cancelled along the way delivers nothing, are rules
/// of the app and live here, whatever the source of the data.
///
/// The type is concrete on purpose. Callers use it directly and tests replace
/// the repository behind it, so a protocol for the use case would add a second
/// seam that nothing needs.
public struct SearchCountriesUseCase: Sendable {
    private let repository: any CountryRepository

    public init(repository: any CountryRepository) {
        self.repository = repository
    }

    /// Returns the countries that match `query`, ordered by relevance: first the
    /// names that start with the query, then the rest, alphabetically within
    /// each group. A name that is exactly the query therefore comes first.
    ///
    /// The order ignores letter case and diacritics, and does not depend on the
    /// order in which the repository returns the countries.
    ///
    /// - Throws: ``CountrySearchError`` when the search fails, or
    ///   `CancellationError` when the calling task is cancelled before the
    ///   repository answers.
    public func execute(_ query: SearchQuery) async throws -> [Country] {
        let countries = try await repository.countries(matching: query)

        // A repository may return normally after the task was cancelled: it can
        // ignore cancellation, and a cache hit has nothing to wait for. With
        // this check, a search cancelled in the meantime throws instead of
        // delivering results.
        try Task.checkCancellation()

        return Self.sort(countries, byRelevanceTo: query)
    }
}

// MARK: - Relevance

private extension SearchCountriesUseCase {
    /// How well the name of a country matches a query. The cases are declared
    /// from most to least relevant, which is the order `Comparable` gives them.
    enum Relevance: Comparable {
        /// The name starts with the query. The exact match needs no case of its
        /// own: it is the shortest name that starts with the query, so
        /// alphabetical order already puts it first.
        case nameStartsWithQuery

        /// The repository matched the country some other way: by the middle of
        /// its name, or by a name the app does not show.
        case other
    }

    static func sort(_ countries: [Country], byRelevanceTo query: SearchQuery) -> [Country] {
        let queryKey = comparisonKey(for: query.value)

        return countries
            .map { country in
                let nameKey = comparisonKey(for: country.name)
                let relevance: Relevance = nameKey.hasPrefix(queryKey) ? .nameStartsWithQuery : .other
                return (relevance: relevance, nameKey: nameKey, country: country)
            }
            // `id` breaks ties between equal names, which makes the order total
            // and so independent of the order of the input.
            .sorted { ($0.relevance, $0.nameKey, $0.country.id) < ($1.relevance, $1.nameKey, $1.country.id) }
            .map(\.country)
    }

    /// The form of a text used to compare names: without letter case or
    /// diacritics, so that "Åland" is ordered and matched as "aland". No locale
    /// takes part, so the result is the same on every device.
    static func comparisonKey(for text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
    }
}
