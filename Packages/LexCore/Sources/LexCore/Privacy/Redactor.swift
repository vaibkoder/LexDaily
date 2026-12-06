import Foundation

public enum RedactionKind: String, Codable, Sendable, Hashable, CaseIterable {
    case alias, term, email, phone, nric, uen, money, date, sector

    /// nric, uen, email, phone → the E3 toggle needs a confirm.
    public var isHighRisk: Bool {
        switch self {
        case .nric, .uen, .email, .phone: true
        default: false
        }
    }
}

public struct Replacement: Codable, Sendable, Hashable {
    public var original: String
    public var placeholder: String
    public var kind: RedactionKind

    public init(original: String, placeholder: String, kind: RedactionKind) {
        self.original = original
        self.placeholder = placeholder
        self.kind = kind
    }
}

public struct RedactionResult: Codable, Sendable, Hashable {
    public var redacted: RedactedText
    public var replacements: [Replacement]

    public init(redacted: RedactedText, replacements: [Replacement]) {
        self.redacted = redacted
        self.replacements = replacements
    }
}

/// The redaction/alias pass (§8). Runs before anything is stored or sent to the AI (invariant 3).
public enum Redactor {
    // MARK: - §8's regexes, in the order they run: email, SG phone, NRIC/FIN, UEN, money.
    static let emailPattern = #"[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}"#
    static let phonePattern = #"(\+65[ -]?)?[689]\d{3}[ -]?\d{4}"#
    static let nricPattern = #"\b[STFGM]\d{7}[A-Z]\b"#
    static let uenPattern = #"\b\d{8,9}[A-Z]\b"#
    /// The digits must end on a digit (so a trailing comma stays in the text), and the optional space
    /// before a suffix is only consumed when a suffix follows (so "$1 and" keeps its space).
    static let moneyPattern = #"(?:S\$|\$)\s?\d(?:[\d,]*\d)?(?:\.\d+)?(?:\s?(?:[Mm]illion|[Tt]housand|[kKmM])\b)?"#

    /// Aliases first (whole word, case-insensitive, longest first), then extra terms (same rule; get
    /// generated `[PARTY A]`, `[PARTY B]`, … placeholders, consistent within `text`), then the regexes.
    /// A match equal to a string in `keepOriginal` is left untouched (and not counted as a replacement).
    public static func redact(_ text: String, aliases: [AliasEntry], extraTerms: [String],
                              keepOriginal: Set<String>) -> RedactionResult {
        var replacements: [Replacement] = []
        var working = text

        let sortedAliases = aliases.filter { !$0.realName.isEmpty }.sorted { $0.realName.count > $1.realName.count }
        for alias in sortedAliases {
            working = wholeWordReplace(working, term: alias.realName, placeholder: alias.placeholder,
                                       kind: .alias, keepOriginal: keepOriginal, into: &replacements)
        }

        // Assign "[PARTY A]", "[PARTY B]", … by where each term is FIRST SEEN in `text` (not by list
        // order), so the letters read naturally; then substitute longest-term-first so e.g. "Acme Group"
        // doesn't leave a stray "Group" once "Acme" has already matched.
        var partyPlaceholders: [String: String] = [:]   // lowercased term -> placeholder
        let dedupedTerms = orderedUniqueLowercased(extraTerms)
        let firstSeen = dedupedTerms.compactMap { term -> (String, Int)? in
            firstOccurrenceIndex(of: term, in: working).map { (term, $0) }
        }.sorted { $0.1 < $1.1 }
        for (term, _) in firstSeen {
            partyPlaceholders[term] = nextPartyPlaceholder(partyPlaceholders.count)
        }
        for term in dedupedTerms where partyPlaceholders[term] == nil {
            partyPlaceholders[term] = nextPartyPlaceholder(partyPlaceholders.count)
        }

        let sortedTerms = extraTerms.filter { !$0.isEmpty }.sorted { $0.count > $1.count }
        for term in sortedTerms {
            guard let placeholder = partyPlaceholders[term.lowercased()] else { continue }
            working = wholeWordReplace(working, term: term, placeholder: placeholder,
                                       kind: .term, keepOriginal: keepOriginal, into: &replacements)
        }

        working = transformMatches(working, pattern: emailPattern, kind: .email,
                                   replacement: { o, _ in keepOriginal.contains(o) ? nil : "[EMAIL]" }, into: &replacements)
        working = transformMatches(working, pattern: phonePattern, kind: .phone,
                                   replacement: { o, _ in keepOriginal.contains(o) ? nil : "[PHONE]" }, into: &replacements)
        working = transformMatches(working, pattern: nricPattern, kind: .nric,
                                   replacement: { o, _ in keepOriginal.contains(o) ? nil : "[NRIC]" }, into: &replacements)
        working = transformMatches(working, pattern: uenPattern, kind: .uen,
                                   replacement: { o, _ in keepOriginal.contains(o) ? nil : "[UEN]" }, into: &replacements)
        working = transformMatches(working, pattern: moneyPattern, kind: .money,
                                   replacement: { o, _ in keepOriginal.contains(o) ? nil : "[AMOUNT]" }, into: &replacements)

        return RedactionResult(redacted: .trusted(working), replacements: replacements)
    }

    /// Every money-shaped substring in `text` (§8's pattern) — for the Anonymiser's `keepOriginal` pass.
    static func findMoneyOriginals(_ text: String) -> [String] {
        guard let re = try? NSRegularExpression(pattern: moneyPattern) else { return [] }
        let ns = text as NSString
        return re.matches(in: text, range: NSRange(location: 0, length: ns.length)).map { ns.substring(with: $0.range) }
    }

    private static func nextPartyPlaceholder(_ index: Int) -> String {
        let letters = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ")
        if index < letters.count { return "[PARTY \(letters[index])]" }
        let first = letters[(index / letters.count) - 1]
        let second = letters[index % letters.count]
        return "[PARTY \(first)\(second)]"
    }

    private static func orderedUniqueLowercased(_ terms: [String]) -> [String] {
        var seen = Set<String>()
        var out: [String] = []
        for t in terms where !t.isEmpty {
            let key = t.lowercased()
            if seen.insert(key).inserted { out.append(key) }
        }
        return out
    }

    private static func firstOccurrenceIndex(of lowercasedTerm: String, in text: String) -> Int? {
        let escaped = NSRegularExpression.escapedPattern(for: lowercasedTerm)
        guard let re = try? NSRegularExpression(pattern: "\\b\(escaped)\\b", options: [.caseInsensitive]) else { return nil }
        let ns = text as NSString
        return re.firstMatch(in: text, range: NSRange(location: 0, length: ns.length))?.range.location
    }

    /// Whole-word (or whole-phrase), case-insensitive replace of one literal term.
    static func wholeWordReplace(_ text: String, term: String, placeholder: String, kind: RedactionKind,
                                 keepOriginal: Set<String>, into replacements: inout [Replacement]) -> String {
        let escaped = NSRegularExpression.escapedPattern(for: term)
        return transformMatches(text, pattern: "\\b\(escaped)\\b", options: [.caseInsensitive], kind: kind,
                                replacement: { o, _ in keepOriginal.contains(o) ? nil : placeholder },
                                into: &replacements)
    }

    /// Scans `text` for `pattern`, replacing each non-overlapping match per `replacement` (the matched
    /// substring plus its capture groups in; the replacement text out, or `nil` to leave the match as-is,
    /// e.g. for `keepOriginal`). Records a `Replacement` for every substitution actually made.
    static func transformMatches(_ text: String, pattern: String, options: NSRegularExpression.Options = [],
                                 kind: RedactionKind, replacement: (String, [String]) -> String?,
                                 into replacements: inout [Replacement]) -> String {
        guard let re = try? NSRegularExpression(pattern: pattern, options: options) else { return text }
        let ns = text as NSString
        var result = ""
        var lastEnd = 0
        for m in re.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            guard m.range.location >= lastEnd else { continue }
            result += ns.substring(with: NSRange(location: lastEnd, length: m.range.location - lastEnd))
            let original = ns.substring(with: m.range)
            var groups: [String] = []
            if m.numberOfRanges > 1 {
                for i in 1..<m.numberOfRanges {
                    let r = m.range(at: i)
                    groups.append(r.location == NSNotFound ? "" : ns.substring(with: r))
                }
            }
            if let newValue = replacement(original, groups) {
                result += newValue
                replacements.append(Replacement(original: original, placeholder: newValue, kind: kind))
            } else {
                result += original
            }
            lastEnd = m.range.location + m.range.length
        }
        result += ns.substring(from: lastEnd)
        return result
    }
}
