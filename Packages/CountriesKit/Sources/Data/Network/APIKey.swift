import Foundation

/// The credential that authenticates requests against the REST Countries API.
///
/// The type is deliberately hard to leak: it redacts itself in every textual
/// representation, so an accidental `print`, string interpolation, log line or
/// `dump` never exposes the secret. Read ``rawValue`` only where a request is
/// signed.
public struct APIKey: Sendable, Equatable {
    /// The secret itself, with surrounding whitespace removed.
    public let rawValue: String

    /// Creates a key, or returns `nil` when `rawValue` is blank.
    public init?(_ rawValue: String) {
        let trimmed = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        self.rawValue = trimmed
    }
}

extension APIKey: CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    public var description: String { "APIKey(<redacted>)" }

    public var debugDescription: String { description }

    /// An empty mirror, so reflection-based tools such as `dump` cannot read the secret.
    public var customMirror: Mirror { Mirror(self, children: []) }
}
