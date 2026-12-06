import Foundation

public struct GradeResult: Codable, Sendable, Hashable {
    public var hits: [Int]
    public var evidence: [Int: String]
    /// Points the answer addressed but stated differently from the rubric, keyed by index, with the
    /// learner's own conflicting words (always a substring of the answer). Never overlaps `hits`.
    public var corrections: [Int: String]
    public var feedback: String

    public init(hits: [Int], evidence: [Int: String], corrections: [Int: String] = [:], feedback: String) {
        self.hits = hits
        self.evidence = evidence
        self.corrections = corrections
        self.feedback = feedback
    }

    private enum CodingKeys: String, CodingKey { case hits, evidence, corrections, feedback }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        hits = try c.decode([Int].self, forKey: .hits)
        evidence = try c.decode([Int: String].self, forKey: .evidence)
        corrections = try c.decodeIfPresent([Int: String].self, forKey: .corrections) ?? [:]
        feedback = try c.decode(String.self, forKey: .feedback)
    }
}

/// Checklist-only grading (never a holistic score). Callers fall back to self-grade on any `AIError`.
public enum AnswerGrader {
    static let feedbackWordCap = 60

    public static func grade(question: Question, answer: RedactedText, llm: any LLMClient) async throws -> GradeResult {
        let P = AIPrompt.Grade.self
        let req = LLMRequest(system: P.system, user: P.user(question: question, answer: answer),
                             output: P.schema, maxTokens: P.maxTokens, promptVersion: P.version)
        let out = try AIPrompt.decode(P.Output.self, from: try await llm.run(req))
        return postCheck(out, rubricCount: question.rubric.count, answer: answer.value)
    }

    /// §7: a hit stands only when its evidence is a normalised substring of the answer; indices must be in
    /// range; feedback is cut to 60 words. A correction ("stated differently") stands only on a point that
    /// isn't a hit, with evidence quoted from the answer — the learner's words, never the model's.
    static func postCheck(_ out: AIPrompt.Grade.Output, rubricCount: Int, answer: String) -> GradeResult {
        var evidence: [Int: String] = [:]
        for p in out.points where p.hit && (0..<rubricCount).contains(p.index) && evidence[p.index] == nil {
            guard GroundingWall.contains(anchor: p.evidence, in: answer) else { continue }
            evidence[p.index] = p.evidence
        }
        var corrections: [Int: String] = [:]
        for p in out.points where !p.hit && p.contradicts == true && (0..<rubricCount).contains(p.index)
            && evidence[p.index] == nil && corrections[p.index] == nil {
            guard !p.evidence.isEmpty, GroundingWall.contains(anchor: p.evidence, in: answer) else { continue }
            corrections[p.index] = p.evidence
        }
        let words = out.feedback.split(whereSeparator: { $0.isWhitespace })
        var feedback = words.prefix(feedbackWordCap).joined(separator: " ")
        if words.count > feedbackWordCap { feedback += "…" }
        return GradeResult(hits: evidence.keys.sorted(), evidence: evidence, corrections: corrections,
                           feedback: feedback)
    }
}
