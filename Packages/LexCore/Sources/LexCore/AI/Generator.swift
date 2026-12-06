import CryptoKit
import Foundation

/// generate → GroundingWall → Verifier; sets conceptIds = [concept.id] + origin + currency.
/// Never throws: any failure means fewer questions, never an unverified one.
public enum Generator {
    public static func generateVerified(concept: Concept, source: Source, passages: [Passage],
                                        formats: [QuestionFormat], llm: any LLMClient, now: Date) async -> [Question] {
        let scoped = passages.filter { concept.passageIds.contains($0.id) }
        let context = scoped.isEmpty ? passages : scoped
        guard !context.isEmpty else { return [] }
        let P = AIPrompt.Generate.self
        var result: [Question] = []
        for format in formats {
            let req = LLMRequest(system: P.system, cachedContext: context.map(AIPrompt.passageBlock),
                                 user: P.user(concept: concept, source: source, format: format),
                                 output: P.schema, maxTokens: P.maxTokens, promptVersion: P.version)
            guard let json = try? await llm.run(req), let out = try? AIPrompt.decode(P.Output.self, from: json)
            else { continue }
            for item in out.questions {
                guard let q = question(from: item, format: format, concept: concept, source: source,
                                       passages: context, now: now),
                      GroundingWall.schemaErrors(q).isEmpty,
                      GroundingWall.check(q, sources: [source.id: source], passages: context).isEmpty,
                      (try? await Verifier.verify(question: q, passages: context, llm: llm)) == true
                else {
                    NSLog("%@", "[AI] generate dropped an item for \(concept.id) (\(format.rawValue))")
                    continue
                }
                result.append(q)
                break   // one verified question per format
            }
        }
        return result
    }

    /// Maps the model's item to a `Question`. nil when a citation names a passage that wasn't sent.
    static func question(from item: AIPrompt.Generate.Item, format: QuestionFormat, concept: Concept,
                         source: Source, passages: [Passage], now: Date) -> Question? {
        let byId = Dictionary(passages.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        var citations: [Citation] = []
        for c in item.citations {
            guard let p = byId[c.passageId] else { return nil }
            citations.append(Citation(id: c.id, source: p.sourceId, locator: p.locator, anchor: c.anchor))
        }
        let clause = item.clause.trimmingCharacters(in: .whitespacesAndNewlines)
        let options = item.options.isEmpty ? nil : item.options
        let digest = SHA256.hash(data: Data((item.prompt + item.modelAnswer).utf8))
        return Question(
            id: "\(concept.id)-\(format.rawValue)-" + digest.prefix(4).map { String(format: "%02x", $0) }.joined(),
            domain: concept.domain, topic: concept.topic,
            category: category(of: format), format: format,
            practiceContext: item.practiceContext, prompt: item.prompt, clause: clause.isEmpty ? nil : clause,
            options: options, answerIndex: options == nil ? nil : item.answerIndex,
            modelAnswer: item.modelAnswer,
            rubric: item.rubric.map { RubricPoint(point: $0.point, cites: $0.cites) },
            citations: citations,
            timeSec: min(max(item.timeSec, 30), 900), difficulty: min(max(item.difficulty, 1), 3),
            currency: worse(item.currency, currency(of: source, now: now)),
            whyItMatters: item.whyItMatters,
            conceptIds: [concept.id],
            origin: .generated(model: ModelConfig.model(for: .main), promptVersion: AIPrompt.Generate.version))
    }

    static func category(of f: QuestionFormat) -> QuestionCategory {
        switch f {
        case .issueSpot, .clauseClinic, .explainIt: .hypothetical
        case .rule, .framework, .distinguish: .operative
        }
    }

    /// From the source's age: past its review horizon → check; superseded → stale.
    static func currency(of source: Source, now: Date) -> Currency {
        if let newer = source.supersededBy {
            return Currency(status: .stale, note: "Superseded by \(newer); do not rely on this source.")
        }
        if let warning = source.currencyWarning, !warning.isEmpty {
            return Currency(status: .check, note: warning)
        }
        if let months = horizonMonths(source.type),
           let limit = Calendar(identifier: .gregorian).date(byAdding: .month, value: months, to: source.asAt),
           now > limit {
            return Currency(status: .check,
                            note: "Source as at \(AIPrompt.day(source.asAt)) is past its \(months)-month horizon; check for later changes.")
        }
        return Currency(status: .current, note: "")
    }

    private static func horizonMonths(_ t: SourceType) -> Int? {
        switch t {
        case .statute, .clientAlert: 12
        case .guidance, .caseNote: 24
        case .textbook, .precedent: 36
        case .ownNotes: nil
        }
    }

    private static func worse(_ a: Currency, _ b: Currency) -> Currency {
        let rank: [CurrencyStatus: Int] = [.current: 0, .check: 1, .stale: 2]
        if rank[a.status]! == rank[b.status]! {
            return a.status == .current ? b : Currency(status: a.status, note: [b.note, a.note].filter { !$0.isEmpty }.joined(separator: " "))
        }
        return rank[a.status]! > rank[b.status]! ? a : b
    }
}
