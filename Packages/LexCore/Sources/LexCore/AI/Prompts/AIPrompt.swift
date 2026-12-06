import Foundation

/// Namespace for the six task prompts (one file each) plus the helpers they share: the schema subset
/// builders (§7: no bounds, no recursion, `additionalProperties: false` everywhere, every property
/// required), the tagged text formats FakeLLM parses back, and JSONValue ⇄ DTO conversion.
enum AIPrompt {
    /// Shared opening for every system prompt.
    static let register = """
    You are Lex, a study aid for one Singapore tech and corporate lawyer. Write in a practitioner register: \
    precise, plain, commercial. You are never a source of law. Use only the material you are given; never \
    add law from memory.
    """

    // MARK: Schema subset

    static func object(_ props: KeyValuePairs<String, JSONValue>) -> JSONValue {
        var p: [String: JSONValue] = [:]
        for (k, v) in props { p[k] = v }
        return .object([
            "type": .string("object"),
            "properties": .object(p),
            "required": .array(props.map { .string($0.key) }),
            "additionalProperties": .bool(false),
        ])
    }

    static let string: JSONValue = .object(["type": .string("string")])
    static let integer: JSONValue = .object(["type": .string("integer")])
    static let boolean: JSONValue = .object(["type": .string("boolean")])

    static func array(_ items: JSONValue) -> JSONValue {
        .object(["type": .string("array"), "items": items])
    }

    static func stringEnum(_ values: [String]) -> JSONValue {
        .object(["type": .string("string"), "enum": .array(values.map { .string($0) })])
    }

    // MARK: Tagged text (FakeLLM parses these back)

    /// One cached-context block per passage. Passage text is stored post-redaction.
    static func passageBlock(_ p: Passage) -> RedactedText {
        .trusted("<passage id=\"\(attr(p.id))\" locator=\"\(attr(p.locator))\">\n\(p.text)\n</passage>")
    }

    static func attr(_ s: String) -> String {
        s.replacingOccurrences(of: "\"", with: "'").replacingOccurrences(of: "\n", with: " ")
    }

    static func day(_ d: Date) -> String {
        d.formatted(Date.ISO8601FormatStyle(timeZone: TimeZone(identifier: "Asia/Singapore")!).year().month().day())
    }

    // MARK: JSONValue ⇄ DTO

    static func decode<T: Decodable>(_ type: T.Type, from json: JSONValue) throws -> T {
        do {
            return try JSONCoding.decoder.decode(T.self, from: JSONCoding.encoder.encode(json))
        } catch {
            throw AIError.badOutput("\(T.self) did not match the output schema")
        }
    }

    static func encode<T: Encodable>(_ value: T) -> JSONValue {
        // Only our own DTOs reach here, so this cannot fail.
        (try? JSONCoding.decoder.decode(JSONValue.self, from: JSONCoding.encoder.encode(value))) ?? .null
    }

    /// The first `n` whitespace-separated words.
    static func words(_ s: String, _ n: Int) -> String {
        s.split(whereSeparator: { $0.isWhitespace }).prefix(n).joined(separator: " ")
    }
}
