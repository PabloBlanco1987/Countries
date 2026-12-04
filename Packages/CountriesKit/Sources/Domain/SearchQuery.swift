import Foundation

/// A search the app is willing to run: the text the user typed, normalized and
/// long enough to be worth a request.
///
/// A value can only be created from text that passes validation, so the use
/// case, the repository and the cache receive a query they never have to check
/// again.
///
/// Only the normalized text is kept. It is what travels to the API and what
/// identifies the search, so " Spain " and "spain" are one query: the same
/// request and the same cache entry.
public struct SearchQuery: Hashable, Sendable {
    /// The shortest text that makes a search. A single character matches too
    /// many countries to be useful and would spend a request on every first
    /// keystroke.
    public static let minimumLength = 2

    /// The normalized text of the search.
    public let value: String

    /// Creates a query from the text the user typed, or returns `nil` when the
    /// normalized text is shorter than ``minimumLength`` characters.
    ///
    /// Normalizing trims the text, collapses inner runs of whitespace into a
    /// single space and lowercases the result. Diacritics are kept: nothing
    /// guarantees that the API treats "é" and "e" alike, so removing them could
    /// change the results.
    public init?(_ text: String) {
        let normalized = text
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
            .lowercased()
            // Swift considers "é" equal to "e" followed by a combining accent,
            // although their bytes differ. Composing the text makes two queries
            // that are equal here identical for the API too.
            .precomposedStringWithCanonicalMapping

        // `count` measures characters as the user perceives them, not bytes.
        guard normalized.count >= Self.minimumLength else { return nil }
        value = normalized
    }
}
