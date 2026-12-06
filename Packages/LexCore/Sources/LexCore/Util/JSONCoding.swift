import Foundation

/// Shared JSON settings: snake_case keys, ISO-8601 dates with fractional seconds.
/// Decoding also accepts ISO-8601 without fractions and date-only `yyyy-MM-dd` (midnight UTC).
/// The key strategies apply to property names only; `[String: …]` dictionary keys (concept ids,
/// JSONValue objects) pass through unchanged.
public enum JSONCoding {
    public static var decoder: JSONDecoder {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        d.dateDecodingStrategy = .custom { decoder in
            let c = try decoder.singleValueContainer()
            let s = try c.decode(String.self)
            if let date = parseDate(s) { return date }
            throw DecodingError.dataCorruptedError(in: c, debugDescription: "unrecognised date \(s)")
        }
        return d
    }

    public static var encoder: JSONEncoder {
        let e = JSONEncoder()
        e.keyEncodingStrategy = .convertToSnakeCase
        e.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        e.dateEncodingStrategy = .custom { date, encoder in
            var c = encoder.singleValueContainer()
            try c.encode(date.formatted(fractional))
        }
        return e
    }

    private static let fractional = Date.ISO8601FormatStyle(includingFractionalSeconds: true)
    private static let whole = Date.ISO8601FormatStyle()
    private static let dateOnly = Date.ISO8601FormatStyle().year().month().day()

    private static func parseDate(_ s: String) -> Date? {
        if let d = try? fractional.parse(s) { return d }
        if let d = try? whole.parse(s) { return d }
        if s.count == 10, let d = try? dateOnly.parse(s) { return d }
        return nil
    }
}
