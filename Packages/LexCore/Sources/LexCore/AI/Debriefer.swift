import Foundation

/// Matter debriefs. Turns arrive already redacted; the codename is the only matter identifier sent.
public enum Debriefer {
    static let maxFollowUps = 2
    static let followUpWordCap = 25

    /// Stored as `.lex` turns. §7: at most 2, each ≤ 25 words.
    public static func followUps(codename: String, turns: [DebriefTurn], llm: any LLMClient) async throws -> [RedactedText] {
        let P = AIPrompt.FollowUp.self
        let req = LLMRequest(system: P.system, user: P.user(codename: codename, turns: turns),
                             output: P.schema, maxTokens: P.maxTokens, promptVersion: P.version)
        let out = try AIPrompt.decode(P.Output.self, from: try await llm.run(req))
        return out.questions
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty && $0.wordCount <= followUpWordCap }
            .prefix(maxFollowUps)
            .map { RedactedText.trusted($0) }
    }

    public static func extract(codename: String, matterId: String, turns: [DebriefTurn], llm: any LLMClient,
                               now: Date) async throws -> (nuggets: [Nugget], toCheck: [ToCheckItem]) {
        let P = AIPrompt.DebriefExtract.self
        let req = LLMRequest(system: P.system, user: P.user(codename: codename, turns: turns),
                             output: P.schema, maxTokens: P.maxTokens, promptVersion: P.version)
        let out = try AIPrompt.decode(P.Output.self, from: try await llm.run(req))
        return postCheck(out, matterId: matterId, turns: turns, now: now)
    }

    /// §7: every quote must be in the user's own turns (normalised), otherwise that nugget or item is dropped.
    static func postCheck(_ out: AIPrompt.DebriefExtract.Output, matterId: String, turns: [DebriefTurn],
                          now: Date) -> (nuggets: [Nugget], toCheck: [ToCheckItem]) {
        let said = turns.filter { $0.role == .user }.map(\.text.value)
        func quoted(_ q: String) -> Bool { said.contains { GroundingWall.contains(anchor: q, in: $0) } }
        func opt(_ s: String) -> String? {
            let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
            return t.isEmpty ? nil : t
        }
        let nuggets = out.nuggets.compactMap { n -> Nugget? in
            guard !n.quotes.isEmpty, n.quotes.allSatisfy(quoted), let happened = opt(n.whatHappened) else { return nil }
            return Nugget(id: "nug-\(UUID().uuidString.lowercased())", matterId: matterId,
                          whatHappened: happened, whatWorked: opt(n.whatWorked) ?? "", wording: opt(n.wording),
                          tags: NuggetTags(dealType: opt(n.tags.dealType), clauseFamily: opt(n.tags.clauseFamily),
                                           side: opt(n.tags.side)),
                          anonymisation: AnonymisationOptions(), createdAt: now, quotes: n.quotes)
        }
        let toCheck = out.toCheck.compactMap { c -> ToCheckItem? in
            guard let claim = opt(c.claim), quoted(c.quote) else { return nil }
            return ToCheckItem(id: "chk-\(UUID().uuidString.lowercased())", claim: claim, quote: c.quote,
                               matterId: matterId, createdAt: now)
        }
        return (nuggets, toCheck)
    }
}
