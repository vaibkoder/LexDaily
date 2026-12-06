import Foundation

/// §10: budgets, blocks, pool order and the drop-order when over budget. This file builds the
/// prioritised `Candidate` list (pool order); `SessionPlanner+Ordering.swift` fills blocks from it,
/// trims to budget and applies the domain/confusable placement rules.
public enum SessionPlanner {
    static let dailyBudget = 900
    static let sprintBudget = 1_200
    static let maintenanceBudget = 300
    static let warmUpTarget = 4
    static let warmUpFloor = 2
    static let warmUpFormats: Set<QuestionFormat> = [.rule, .framework, .distinguish]

    /// A concept's linked question, tagged with its pool-order tier (0 = highest priority) and,
    /// for probes, which one.
    struct Candidate {
        var conceptId: String
        var question: Question
        var tier: Int
        var probe: ProbeKind?
    }

    public static func plan(now: Date, mode: SessionMode, settings: AppSettings, concepts: [Concept],
                            states: [String: ConceptState], questions: [Question], history: [ReviewEvent],
                            calendar: Calendar) -> [SessionItem] {
        let scheduler = FSRSScheduler()
        func state(for conceptId: String) -> ConceptState {
            states[conceptId] ?? scheduler.newState(conceptId: conceptId, now: now)
        }

        // MARK: Eligibility — area/sprint filter (§10: nil-domain concepts, e.g. nuggets, are never
        // filtered out), retired/stale concepts excluded.
        let eligible = concepts.filter { concept in
            guard concept.status != .stale, concept.status != .retired else { return false }
            if mode == .sprint, let sprint = settings.sprint {
                guard Taxonomy.areaKey(forDomain: concept.domain) == sprint.domain else { return false }
                return sprint.topics.isEmpty || sprint.topics.contains(concept.topic)
            }
            guard let key = Taxonomy.areaKey(forDomain: concept.domain) else { return true }
            return settings.areas.contains(key)
        }

        // MARK: Pool order 1 — yesterday's confidently-wrong concepts (included, first within block).
        let dayStart = calendar.startOfDay(for: now)
        let yesterdayStart = calendar.date(byAdding: .day, value: -1, to: dayStart) ?? dayStart
        var confidentlyWrong: [String] = []
        for event in history where event.answeredAt >= yesterdayStart && event.answeredAt < dayStart {
            for (conceptId, rating) in event.conceptRatings
            where RatingMapper.isConfidentlyWrong(confidence: event.confidence, rating: rating) {
                if !confidentlyWrong.contains(conceptId) { confidentlyWrong.append(conceptId) }
            }
        }

        var tier: [String: Int] = [:]
        var probe: [String: ProbeKind] = [:]
        let eligibleIds = Set(eligible.map(\.id))
        for id in confidentlyWrong where eligibleIds.contains(id) {
            tier[id] = 0
            probe[id] = .confidentlyWrong
        }

        // MARK: Pool order 2 — overdue, most overdue first. Pool order 5 — new concepts (no cap).
        // Concepts that are neither due nor new are only in the session as a probe (below).
        var overdue: [(id: String, due: Date)] = []
        var freshIds: [String] = []
        for c in eligible where tier[c.id] == nil {
            let s = state(for: c.id)
            if s.phase == .new {
                freshIds.append(c.id)
            } else if s.due <= now {
                overdue.append((c.id, s.due))
            }
        }
        for o in overdue.sorted(by: { $0.due < $1.due }) { tier[o.id] = 1 }

        // MARK: Pool order 3 — one rust probe, from the lowest-average-retrievability area.
        var byArea: [String: [(id: String, r: Double)]] = [:]
        for c in eligible where tier[c.id] == nil {
            guard let key = Taxonomy.areaKey(forDomain: c.domain) else { continue }
            let s = state(for: c.id)
            guard s.phase != .new, let r = scheduler.retrievability(s, at: now) else { continue }
            byArea[key, default: []].append((c.id, r))
        }
        if let rustyArea = byArea.min(by: { areaAverage($0.value) < areaAverage($1.value) }),
           let rustiest = rustyArea.value.min(by: { $0.r < $1.r }) {
            tier[rustiest.id] = 2
            probe[rustiest.id] = .rust
        }

        // MARK: Pool order 4 — one coverage probe, a concept never reviewed.
        if let coverageId = freshIds.first(where: { tier[$0] == nil }) {
            tier[coverageId] = 3
            probe[coverageId] = .coverage
            freshIds.removeAll { $0 == coverageId }
        }
        for id in freshIds where tier[id] == nil { tier[id] = 4 }

        // MARK: Candidate (concept, question) pairs, tier + shortest-timeSec ordered.
        var candidates: [Candidate] = []
        for c in eligible {
            guard let t = tier[c.id] else { continue }
            for q in questions where q.retiredReason == nil && q.currency.status != .stale
                                    && (q.conceptIds ?? [q.id]).contains(c.id) {
                candidates.append(Candidate(conceptId: c.id, question: q, tier: t, probe: probe[c.id]))
            }
        }
        candidates.sort { a, b in
            if a.tier != b.tier { return a.tier < b.tier }
            if a.question.timeSec != b.question.timeSec { return a.question.timeSec < b.question.timeSec }
            return a.question.id < b.question.id
        }

        let budget = mode == .sprint ? sprintBudget : (mode == .maintenance ? maintenanceBudget : dailyBudget)
        return assembleSession(mode: mode, budget: budget, candidates: candidates)
    }

    private static func areaAverage(_ values: [(id: String, r: Double)]) -> Double {
        values.map(\.r).reduce(0, +) / Double(values.count)
    }
}
