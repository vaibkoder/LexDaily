import Foundation

/// §8: money ranges reuse the Redactor's own money regex via `keepOriginal` (so `S$1.2m` survives the
/// Redactor pass unredacted), then get bucketed here — never turned into a bare `[AMOUNT]`. Dates and
/// sector words are Anonymiser-only; the Redactor doesn't know about either.
///
/// Aliases are ALWAYS applied, whatever the options say: the alias list is the confidentiality wall
/// (invariants 3 and 5). `namesToPlaceholders` has no further effect here — `apply` takes no extra
/// terms, so there is no generic name/party handling for it to switch.
public enum Anonymiser {
    private static let sectorWords = ["hotel", "casino", "bank", "hospital", "clinic", "airline",
                                      "insurer", "telco", "school", "fund"]

    public static func apply(_ text: String, options: AnonymisationOptions, aliases: [AliasEntry]) -> RedactionResult {
        let keepOriginal: Set<String> = options.amountsToRanges ? Set(Redactor.findMoneyOriginals(text)) : []
        let base = Redactor.redact(text, aliases: aliases, extraTerms: [], keepOriginal: keepOriginal)
        var working = base.redacted.value
        var replacements = base.replacements

        if options.amountsToRanges {
            // Bucket each money match in place, by its match range — never a find-and-replace of the
            // original string, which corrupts overlapping amounts ("$1" inside "$10,000"). An amount
            // that can't be parsed is still hidden, as a plain [AMOUNT].
            working = Redactor.transformMatches(working, pattern: Redactor.moneyPattern, kind: .money,
                                                replacement: { original, _ in amountRange(for: original) ?? "[AMOUNT]" },
                                                into: &replacements)
        }

        if options.datesToMonths {
            working = redactDates(working, into: &replacements)
        }

        if options.hideSector {
            for word in sectorWords {
                working = Redactor.wholeWordReplace(working, term: word, placeholder: "[SECTOR]",
                                                    kind: .sector, keepOriginal: [], into: &replacements)
            }
        }

        return RedactionResult(redacted: .trusted(working), replacements: replacements)
    }

    // MARK: - Amount buckets: <S$100k · S$100k–1m · S$1–5m · S$5–20m · >S$20m

    private static func amountRange(for original: String) -> String? {
        guard let dollars = parseDollars(original) else { return nil }
        switch dollars {
        case ..<100_000: return "<S$100k"
        case 100_000..<1_000_000: return "S$100k–1m"
        case 1_000_000..<5_000_000: return "S$1–5m"
        case 5_000_000..<20_000_000: return "S$5–20m"
        default: return ">S$20m"
        }
    }

    private static func parseDollars(_ original: String) -> Double? {
        var s = original.trimmingCharacters(in: .whitespaces)
        s = s.replacingOccurrences(of: "S$", with: "").replacingOccurrences(of: "$", with: "")
        s = s.replacingOccurrences(of: ",", with: "")
        let lower = s.lowercased()
        var multiplier = 1.0
        for (suffix, m) in [("million", 1_000_000.0), ("thousand", 1_000.0), ("m", 1_000_000.0), ("k", 1_000.0)] {
            if lower.hasSuffix(suffix) {
                multiplier = m
                s = String(s.dropLast(suffix.count))
                break
            }
        }
        s = s.trimmingCharacters(in: .whitespaces)
        guard let value = Double(s) else { return nil }
        return value * multiplier
    }

    // MARK: - Dates → month-year

    private static let monthNames = ["January", "February", "March", "April", "May", "June",
                                     "July", "August", "September", "October", "November", "December"]

    /// Full names first, then abbreviations ("Sept" before "Sep").
    private static let monthAlternation = (monthNames + ["Jan", "Feb", "Mar", "Apr", "Jun", "Jul", "Aug",
                                                         "Sept", "Sep", "Oct", "Nov", "Dec"]).joined(separator: "|")

    private static func redactDates(_ text: String, into replacements: inout [Replacement]) -> String {
        var working = text
        let monthAlt = monthAlternation

        // "24 September 2026" / "24 Sep 2026" / "24th Sept. 2026"
        working = Redactor.transformMatches(
            working, pattern: "\\b\\d{1,2}(?:st|nd|rd|th)?\\s+(\(monthAlt))\\.?,?\\s+(\\d{4})\\b",
            options: [.caseInsensitive], kind: .date,
            replacement: { _, groups in monthYear(month: groups[0], year: groups[1]) }, into: &replacements)

        // "September 24, 2026" / "Sep 24 2026"
        working = Redactor.transformMatches(
            working, pattern: "\\b(\(monthAlt))\\.?\\s+\\d{1,2}(?:st|nd|rd|th)?,?\\s+(\\d{4})\\b",
            options: [.caseInsensitive], kind: .date,
            replacement: { _, groups in monthYear(month: groups[0], year: groups[1]) }, into: &replacements)

        // SG day-first "24/09/2026" (also "24-09-2026", "24.09.2026")
        working = Redactor.transformMatches(
            working, pattern: "\\b(\\d{1,2})[/.-](\\d{1,2})[/.-](\\d{4})\\b",
            kind: .date,
            replacement: { _, groups in
                guard let d = Int(groups[0]), (1...31).contains(d),
                      let m = Int(groups[1]), (1...12).contains(m) else { return nil }
                return "\(monthNames[m - 1]) \(groups[2])"
            }, into: &replacements)

        // ISO "2026-09-24"
        working = Redactor.transformMatches(
            working, pattern: "\\b(\\d{4})-(\\d{2})-\\d{2}\\b",
            kind: .date,
            replacement: { _, groups in
                guard let m = Int(groups[1]), (1...12).contains(m) else { return nil }
                return "\(monthNames[m - 1]) \(groups[0])"
            }, into: &replacements)

        return working
    }

    /// A full or abbreviated month name ("Sep", "Sept", "september"), matched by its first 3 letters.
    private static func monthYear(month: String, year: String) -> String? {
        let prefix = month.prefix(3).lowercased()
        guard let match = monthNames.first(where: { $0.prefix(3).lowercased() == prefix }) else { return nil }
        return "\(match) \(year)"
    }
}
