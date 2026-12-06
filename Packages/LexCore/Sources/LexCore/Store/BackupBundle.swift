import Foundation

/// Everything except aliases (aliases are device-only, invariant 5).
public enum BackupBundle {
    private struct DTO: Codable {
        var generatedQuestions: [Question]
        var retiredReasons: [String: String]
        var disabledQuestionIds: [String]
        var concepts: [Concept]
        var conceptStates: [String: ConceptState]
        var events: [ReviewEvent]
        var sessions: [SessionRecord]
        var userSources: [Source]
        var passages: [String: [Passage]]
        var nuggets: [Nugget]
        var matters: [Matter]
        var debriefs: [Debrief]
        var toCheck: [ToCheckItem]
        var settings: AppSettings
        var acknowledgements: [Acknowledgement]
        var questState: QuestState?
    }

    public static func export(_ r: Repositories) async throws -> Data {
        let allQuestions = await r.questions.all()
        // `origin == nil` ⇒ seed (§5.1); anything else was generated or came from a nugget.
        let generated = allQuestions.filter { $0.origin != nil }
        var retired: [String: String] = [:]
        for q in allQuestions where q.retiredReason != nil { retired[q.id] = q.retiredReason }
        let activeIds = Set((await r.questions.active()).map(\.id))
        let disabled = allQuestions
            .filter { $0.retiredReason == nil && $0.currency.status != .stale && !activeIds.contains($0.id) }
            .map(\.id)

        let userSources = (await r.sources.sources()).filter { !$0.isSeed }
        var passages: [String: [Passage]] = [:]
        for s in userSources { passages[s.id] = await r.sources.passages(sourceId: s.id) }

        let dto = DTO(generatedQuestions: generated, retiredReasons: retired, disabledQuestionIds: disabled,
                      concepts: await r.concepts.all(), conceptStates: await r.concepts.states(),
                      events: await r.events.all(), sessions: await r.sessions.all(),
                      userSources: userSources, passages: passages,
                      nuggets: await r.nuggets.all(),
                      matters: await r.matters.matters(), debriefs: await r.matters.debriefs(),
                      toCheck: await r.matters.toCheck(),
                      settings: await r.settings.settings(),
                      acknowledgements: await r.settings.acknowledgements(),
                      questState: await r.settings.questState())
        return try JSONCoding.encoder.encode(dto)
    }

    public static func restore(_ data: Data, into r: Repositories) async throws {
        let dto = try JSONCoding.decoder.decode(DTO.self, from: data)

        if !dto.generatedQuestions.isEmpty { await r.questions.add(dto.generatedQuestions) }
        for (id, reason) in dto.retiredReasons { await r.questions.retire(id, reason: reason) }
        for id in dto.disabledQuestionIds { await r.questions.setEnabled(id, false) }

        if !dto.concepts.isEmpty { await r.concepts.upsert(dto.concepts) }
        for state in dto.conceptStates.values { await r.concepts.setState(state) }

        // Restoring into an empty log reproduces the same seq/prevHash/hash chain: `append` derives
        // them from the log's own position, not from the incoming event's fields.
        for e in dto.events { _ = await r.events.append(e) }

        // Sessions can't keep their original id (`start` always mints a fresh UUID); this reconstructs
        // the record's shape (mode, times, questions, completion), not its identity.
        for s in dto.sessions {
            let rec = await r.sessions.start(mode: s.mode, at: s.startedAt)
            await r.sessions.finish(rec.id, completed: s.completed, at: s.endedAt ?? s.startedAt, questionIds: s.questionIds)
        }

        for s in dto.userSources { await r.sources.add(s, passages: dto.passages[s.id] ?? []) }
        for n in dto.nuggets { try await r.nuggets.add(n) }
        for m in dto.matters { await r.matters.upsert(m) }
        for d in dto.debriefs { await r.matters.saveDebrief(d) }
        for t in dto.toCheck { await r.matters.upsertToCheck(t) }

        let settings = dto.settings
        await r.settings.update { $0 = settings }
        for a in dto.acknowledgements { await r.settings.acknowledge(at: a.acknowledgedAt) }
        if let qs = dto.questState { await r.settings.setQuestState(qs) }
        // Aliases are never exported or restored (invariant 5: device-only).
    }
}
