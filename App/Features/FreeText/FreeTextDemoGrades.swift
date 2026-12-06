import Foundation
import LexCore

// RD3 — DEBUG `-screen B5/B6/B7:<state>` grades, shaped like a real `AnswerGrader` result: a point
// counts as hit only when it has evidence that is a substring of the learner's answer (the same wall
// `AnswerGrader.postCheck` applies), so the demo never shows a "Covered" the grader couldn't produce.

enum FreeTextDemoGrades {
    /// `red` → no points, `green` → every point, anything else (`orange`, `citation`, `bottom`) → the first
    /// half. `evidence[i]` is the quote for point `i`; points without a verifiable quote are left missing.
    static func grade(_ state: String?, total: Int, answer: String, evidence: [String]) -> FreeTextGradeState {
        let wanted: Range<Int>
        switch state {
        case "red", "currency": wanted = 0..<0
        case "correction": wanted = 1..<max(2, total / 2 + 1)
        case "green": wanted = 0..<total
        default: wanted = 0..<max(1, total / 2)
        }
        var quotes: [Int: String] = [:]
        for i in wanted where i < evidence.count && GroundingWall.contains(anchor: evidence[i], in: answer) {
            quotes[i] = evidence[i]
        }
        // `correction`: point 0 "stated differently", quoting the learner's own clause — the same wall as a hit.
        var corrections: [Int: String] = [:]
        if state == "correction", let first = evidence.first, GroundingWall.contains(anchor: first, in: answer) {
            corrections[0] = first
        }
        return FreeTextGradeState(hits: Set(quotes.keys), feedback: "", grader: .ai, evidence: quotes,
                                  corrections: corrections)
    }

    /// The answer's clauses (split on commas, semicolons and sentence-ending full stops — not "12.1"),
    /// for demo answers without a hand-written evidence list.
    static func clauses(of answer: String) -> [String] {
        answer.split(separator: /[,;]|\.(?:\s|$)/)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { $0.split(separator: " ").count >= 3 }
    }
}
