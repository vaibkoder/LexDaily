import Foundation
import LexCore

// S3 — shared free-text grading flow for B4/B6/B7. The answer is always redacted before it
// reaches the AI (invariant 3), then graded via `AnswerGrader` through `services.ai`. Any
// `AIError` (no key, offline, a lapsed acknowledgement, a rate limit, a bad response) falls
// back to a self-grade the user ticks themselves, so every free-text format keeps working with
// no key (architecture §7 "Self-grade fallback").

/// Where a format view is in its answer → grade → continue flow.
enum FreeTextPhase: Equatable { case answering, grading, graded }

/// The result shown on the B5 graded sheet, whether it came from `AnswerGrader` or the user's
/// own tick-list. `hits` and `overridden` map straight onto `ItemOutcome.rubricHits`/`.overridden`.
struct FreeTextGradeState {
    var hits: Set<Int>
    var feedback: String
    var grader: GraderKind
    /// The grader's quote from the learner's own answer per hit point. `AnswerGrader.postCheck` keeps a
    /// hit only when this is a substring of the (redacted) answer, so it's the learner's words, never a claim.
    var evidence: [Int: String] = [:]
    /// Points the answer addressed but stated differently from the rubric (`AnswerGrader` corrections):
    /// the learner's own conflicting words, checked to be a substring of the answer. Never a hit.
    var corrections: [Int: String] = [:]
    var overridden = false
    var disputed = false
    var flag: FlagReason?

    var isSelfGraded: Bool { grader == .selfGraded }
}

enum FreeTextGrading {
    /// The card's word cap for B4/B6 ("TextAreaAnswer ≤ 150 words").
    static let wordCap = 150

    static func wordCount(_ text: String) -> Int {
        text.split(whereSeparator: { $0.isWhitespace || $0.isNewline }).count
    }

    /// B7's sentence cap, read from the prompt's own wording ("four" → 4, "three" → 3, default 3).
    static func sentenceCap(fromPrompt prompt: String) -> Int {
        let lower = prompt.lowercased()
        if lower.contains("four") { return 4 }
        if lower.contains("three") { return 3 }
        return 3
    }

    static func sentenceCount(_ text: String) -> Int {
        text.split(whereSeparator: { ".!?".contains($0) })
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .count
    }

    /// The B5 sheet colour (00-master.md decisions): all points → green, some → orange, none → red.
    static func tone(hits: Int, total: Int) -> FeedbackSheet.Tone {
        guard total > 0, hits > 0 else { return .red }
        return hits == total ? .green : .orange
    }

    /// Redacts `answer` with the current alias list, then grades it against `question`'s rubric.
    /// Throws whatever `AIGate` throws (`AIError`) — callers self-grade on any failure.
    static func grade(question: Question, answer: String, aliases: [AliasEntry], ai: AIGate) async throws
        -> (state: FreeTextGradeState, redacted: RedactedText) {
        let redacted = Redactor.redact(answer, aliases: aliases, extraTerms: [], keepOriginal: []).redacted
        let result = try await AnswerGrader.grade(question: question, answer: redacted, llm: ai)
        // Invariant 1: the grader's free-text `feedback` is an uncited claim, so it's never shown. The
        // sheet shows only the rubric points, their source quotes and canned copy (`cannedFeedback`).
        return (FreeTextGradeState(hits: Set(result.hits), feedback: "", grader: .ai, evidence: result.evidence,
                                   corrections: result.corrections),
                redacted)
    }

    /// The short tone word beside the result summary — fixed copy that makes no legal claim.
    static func toneWord(hits: Int, total: Int) -> String {
        switch tone(hits: hits, total: total) {
        case .green: return "All covered"
        case .orange: return "Partly covered"
        default: return "Not covered yet"
        }
    }

    /// The always-available fallback: nothing pre-ticked — the user says what they covered.
    static func selfGrade() -> FreeTextGradeState {
        FreeTextGradeState(hits: [],
                           feedback: "You graded yourself — no AI check this time. Tick what you covered.",
                           grader: .selfGraded)
    }
}

/// Display copy for the B5 "Flag question" picker's options (`FlagReason.allCases`).
extension FlagReason {
    var label: String {
        switch self {
        case .wrongLaw: return "Wrong law"
        case .outOfDate: return "Out of date"
        case .notUseful: return "Not useful"
        case .other: return "Other"
        }
    }
}
