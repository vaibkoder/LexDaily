import Foundation

/// The type-level confidentiality wall. There is deliberately NO public init: only LexCore
/// (Redactor, Anonymiser, seed/passage wrapping) can mint one, via `trusted(_:)`.
/// Decodable exists only so the Store can persist `DebriefTurn`; the reviewer greps for decoding
/// `RedactedText` outside Store/.
public struct RedactedText: Codable, Sendable, Hashable {
    public let value: String

    private init(value: String) { self.value = value }

    internal static func trusted(_ s: String) -> RedactedText { RedactedText(value: s) }
}
