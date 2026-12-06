import Foundation

/// The LLM second pass after the deterministic grounding wall.
public enum Verifier {
    /// `false` ⇒ discard. Fails closed: only `supported == true` with nothing listed as unsupported passes.
    public static func verify(question: Question, passages: [Passage], llm: any LLMClient) async throws -> Bool {
        guard !passages.isEmpty else { return false }
        let P = AIPrompt.Verify.self
        var pidByCitation: [String: String] = [:]
        for c in question.citations {
            let hit = passages.first { $0.sourceId == c.source && GroundingWall.contains(anchor: c.anchor, in: $0.text) }
                ?? passages.first { $0.sourceId == c.source && $0.locator == c.locator }
            pidByCitation[c.id] = hit?.id
        }
        let req = LLMRequest(system: P.system, cachedContext: passages.map(AIPrompt.passageBlock),
                             user: P.user(question: question, passageIdByCitation: pidByCitation),
                             output: P.schema, maxTokens: P.maxTokens, promptVersion: P.version)
        let out = try AIPrompt.decode(P.Output.self, from: try await llm.run(req))
        return out.supported && out.unsupported.allSatisfy { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }
}
