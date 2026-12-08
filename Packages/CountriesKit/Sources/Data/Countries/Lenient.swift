/// A value that is allowed not to decode.
///
/// Decoding an array fails as a whole as soon as one of its elements fails.
/// Wrapping the elements makes each of them decode on its own: one that is not
/// what `Wrapped` expects becomes `nil`, and the others are kept.
struct Lenient<Wrapped: Decodable & Sendable>: Sendable {
    /// The decoded value, or `nil` if it could not be decoded.
    let value: Wrapped?
}

extension Lenient: Decodable {
    init(from decoder: any Decoder) throws {
        value = try? Wrapped(from: decoder)
    }
}
