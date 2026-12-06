import Foundation

/// The Swift port of scripts/check_questions.py (C3). `normalise`/`contains` are real from W0b.
///
/// `schemaErrors` covers everything the Python script checks that needs only the question itself.
/// `check` adds the parts that need the user's library: the citation's source must exist, and its
/// anchor must actually appear in that source's passages (on page N/N+1 for a paged citation, or
/// anywhere in the source's other passages).
public enum GroundingWall {
    /// == check_questions.py `norm()`: lower-case, then drop every code point outside `[a-z0-9]`.
    public static func normalise(_ s: String) -> String {
        var out = String.UnicodeScalarView()
        for u in s.lowercased().unicodeScalars where ("a"..."z").contains(u) || ("0"..."9").contains(u) {
            out.append(u)
        }
        return String(out)
    }

    /// True when the normalised anchor is a substring of the normalised text. An empty anchor never matches.
    public static func contains(anchor: String, in text: String) -> Bool {
        let a = normalise(anchor)
        return !a.isEmpty && normalise(text).contains(a)
    }

    private static let bannedPattern =
        #"(?i)\b(justif\w*|historical origins?|rationale for|policy reasons?|discuss\b|critically)\b"#

    private static let formatsByCategory: [QuestionCategory: Set<QuestionFormat>] = [
        .hypothetical: [.issueSpot, .clauseClinic, .explainIt],
        .operative: [.rule, .framework, .distinguish]
    ]

    /// Every question decoded from `data/questions/*.json` already has these fields (the JSON
    /// wouldn't decode otherwise); this mirrors the Python script's REQUIRED loop for the string/array
    /// fields that could still be empty. Like the Python, any of these missing short-circuits every
    /// other check.
    private static func requiredMissingErrors(_ q: Question) -> [String] {
        var errs: [String] = []
        if q.id.isEmpty { errs.append("missing id") }
        if q.domain.isEmpty { errs.append("missing domain") }
        if q.topic.isEmpty { errs.append("missing topic") }
        if q.practiceContext.isEmpty { errs.append("missing practice_context") }
        if q.prompt.isEmpty { errs.append("missing prompt") }
        if q.modelAnswer.isEmpty { errs.append("missing model_answer") }
        if q.rubric.isEmpty { errs.append("missing rubric") }
        if q.citations.isEmpty { errs.append("missing citations") }
        if q.whyItMatters.isEmpty { errs.append("missing why_it_matters") }
        return errs
    }

    /// Every check that needs only `q` itself (not the library). Assumes the required fields are present.
    private static func schemaOnlyErrors(_ q: Question) -> [String] {
        var errs: [String] = []

        if let allowed = formatsByCategory[q.category], !allowed.contains(q.format) {
            errs.append("format \(q.format.rawValue) not allowed for category \(q.category.rawValue)")
        }
        if q.format == .clauseClinic && (q.clause ?? "").isEmpty {
            errs.append("clause-clinic needs a clause")
        }
        if let options = q.options {
            let validIndex = q.answerIndex.map { $0 >= 0 && $0 < options.count } ?? false
            if !validIndex {
                errs.append("options without a valid answer_index")
            }
        }
        if q.prompt.range(of: bannedPattern, options: .regularExpression) != nil {
            errs.append("prompt looks academic/theoretical")
        }
        if q.category == .hypothetical {
            let n = q.prompt.wordCount
            if n > 110 { errs.append("hypothetical prompt too long (\(n) words > 110)") }
        }
        let ansWords = q.modelAnswer.wordCount
        if ansWords > 170 { errs.append("model_answer too long (\(ansWords) words > 170)") }

        if !(3...5).contains(q.rubric.count) {
            errs.append("rubric must have 3–5 points (has \(q.rubric.count))")
        }
        let cids = Set(q.citations.map(\.id))
        for rp in q.rubric {
            if rp.cites.isEmpty || !Set(rp.cites).isSubset(of: cids) {
                errs.append("rubric point without valid citation: \(String(rp.point.prefix(50)))")
            }
        }
        for c in q.citations {
            let words = c.anchor.wordCount
            if !(6...15).contains(words) {
                errs.append("\(c.id): anchor must be 6–15 words (has \(words))")
            }
            if normalise(c.anchor).count < 20 {
                errs.append("\(c.id): anchor too short to be distinctive")
            }
        }
        return errs
    }

    public static func schemaErrors(_ q: Question) -> [String] {
        let missing = requiredMissingErrors(q)
        return missing.isEmpty ? schemaOnlyErrors(q) : missing
    }

    /// A citation's locator reads as a printed page (`p 5`, `p5`, …) for a paged source.
    private static func pagedPageNumber(_ locator: String) -> Int? {
        let s = locator.trimmingCharacters(in: .whitespaces)
        guard s.hasPrefix("p") else { return nil }
        let rest = s.dropFirst().trimmingCharacters(in: .whitespaces)
        guard !rest.isEmpty, rest.allSatisfy(\.isNumber) else { return nil }
        return Int(rest)
    }

    /// [] = pass. Adds, on top of `schemaErrors`: the citation's source must be in `sources`, and its
    /// anchor must appear in that source's passages — for a paged source (every passage is `p N`) the
    /// locator must be `p N` and the anchor on page N or N+1; otherwise anywhere across its passages.
    public static func check(_ q: Question, sources: [String: Source], passages: [Passage]) -> [String] {
        let required = requiredMissingErrors(q)
        if !required.isEmpty { return required }

        var errs = schemaOnlyErrors(q)
        let passagesBySource = Dictionary(grouping: passages, by: \.sourceId)

        for c in q.citations {
            guard let source = sources[c.source] else {
                errs.append("\(c.id): unknown source \(c.source)")
                continue
            }
            // Mirrors the Python: a too-short anchor already failed above; skip the (meaningless) text search.
            if normalise(c.anchor).count < 20 { continue }

            let sourcePassages = passagesBySource[source.id] ?? []
            // Python decides "paged" from the source's registry `format` (paged-jsonl). The Swift
            // `Source` has no format field, so a source is paged when every one of its passages carries
            // a printed-page locator. For a paged source the citation must be `p N`; for any other
            // source the locator's shape doesn't matter and the anchor is searched across all passages.
            let isPaged = !sourcePassages.isEmpty && sourcePassages.allSatisfy { pagedPageNumber($0.locator) != nil }
            if isPaged {
                guard let page = pagedPageNumber(c.locator) else {
                    errs.append("\(c.id): locator must be 'p NNN' for \(c.source)")
                    continue
                }
                let onPage: (Int) -> Bool = { p in
                    sourcePassages.contains { pagedPageNumber($0.locator) == p && contains(anchor: c.anchor, in: $0.text) }
                }
                if !(onPage(page) || onPage(page + 1)) {
                    errs.append("\(c.id): anchor not on p \(page)")
                }
            } else {
                let combined = sourcePassages.map(\.text).joined(separator: " ")
                if !contains(anchor: c.anchor, in: combined) {
                    errs.append("\(c.id): anchor not found in \(c.source)")
                }
            }
        }
        return errs
    }
}
