import CryptoKit
import Foundation

public struct ConceptProposal: Codable, Sendable, Hashable {
    public var concept: Concept
    public var anchor: String
    public var anchorPassageId: String

    public init(concept: Concept, anchor: String, anchorPassageId: String) {
        self.concept = concept
        self.anchor = anchor
        self.anchorPassageId = anchorPassageId
    }
}

/// Passages (sent as cached context) → `.proposed` concepts for triage. Nothing is scheduled until accepted.
public enum ConceptExtractor {
    public static func extract(source: Source, passages: [Passage], llm: any LLMClient) async throws -> [ConceptProposal] {
        guard !passages.isEmpty else { return [] }
        let P = AIPrompt.Extract.self
        let req = LLMRequest(system: P.system, cachedContext: passages.map(AIPrompt.passageBlock),
                             user: P.user(source: source), output: P.schema,
                             maxTokens: P.maxTokens, promptVersion: P.version)
        let out = try AIPrompt.decode(P.Output.self, from: try await llm.run(req))
        return postCheck(out, source: source, passages: passages)
    }

    /// §7: the anchor is 6–15 words and `GroundingWall.contains` its passage; the domain is an area name.
    static func postCheck(_ out: AIPrompt.Extract.Output, source: Source, passages: [Passage]) -> [ConceptProposal] {
        let byId = Dictionary(passages.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        let areaNames = Set(Taxonomy.areas.map(\.name))
        var seen = Set<String>()
        return out.concepts.compactMap { item in
            let statement = item.statement.trimmingCharacters(in: .whitespacesAndNewlines)
            let key = GroundingWall.normalise(statement)
            guard !key.isEmpty, !seen.contains(key),
                  areaNames.contains(item.domain),
                  (6...15).contains(item.anchor.wordCount),
                  let anchorPassage = byId[item.anchorPassageId],
                  GroundingWall.contains(anchor: item.anchor, in: anchorPassage.text)
            else { return nil }
            seen.insert(key)
            var passageIds = [anchorPassage.id]
            for id in item.passageIds where byId[id] != nil && !passageIds.contains(id) { passageIds.append(id) }
            let concept = Concept(id: conceptId(sourceId: source.id, key: key), statement: statement,
                                  domain: item.domain, topic: item.topic, lawTags: item.lawTags,
                                  practiceTags: item.practiceTags, jurisdiction: source.jurisdiction,
                                  passageIds: passageIds, sourceIds: [source.id], status: .proposed)
            return ConceptProposal(concept: concept, anchor: item.anchor, anchorPassageId: anchorPassage.id)
        }
    }

    /// Stable across batches, so the same statement from the same source dedupes to one id.
    private static func conceptId(sourceId: String, key: String) -> String {
        let digest = SHA256.hash(data: Data("\(sourceId)|\(key)".utf8))
        return "\(sourceId)-c-" + digest.prefix(5).map { String(format: "%02x", $0) }.joined()
    }
}
