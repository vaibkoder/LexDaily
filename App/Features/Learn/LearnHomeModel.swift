import Foundation
import LexCore

/// A loaded snapshot of everything B1 renders, refreshed whenever `LearnHome` reappears (it has no
/// long-lived state of its own — repositories are the source of truth).
struct LearnHomeModel {
    var settings = AppSettings()
    var streak = StreakSummary(weeks: 0, target: 5, daysThisWeek: 0, freezesBanked: 0, recentWeeks: [])
    var concepts: [Concept] = []
    var sources: [Source] = []
    var states: [String: ConceptState] = [:]
    var nuggetCount = 0
    var planned: [SessionItem] = []
    var mode: SessionMode = .daily

    /// Rounded up, never 0 (so an empty/near-empty demo session doesn't read "0 min").
    var todayMinutes: Int {
        max(1, Int((Double(planned.reduce(0) { $0 + $1.question.timeSec }) / 60).rounded()))
    }

    static func load(services: AppServices) async -> LearnHomeModel {
        let now = services.clock.now
        let settings = await services.repos.settings.settings()
        let concepts = await services.repos.concepts.all()
        let states = await services.repos.concepts.states()
        let events = await services.repos.events.all()
        let questions = await services.repos.questions.active()
        let sessions = await services.repos.sessions.all()
        let weekStart = services.clock.calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? now
        let questState = await services.repos.settings.questState() ?? QuestState(weekStart: weekStart, quests: [])

        let streak = ProgressMath.streak(sessions: sessions, settings: settings, quests: questState,
                                         now: now, calendar: services.clock.calendar)
        let mode = todayMode(settings: settings, now: now)
        let planned = SessionPlanner.plan(now: now, mode: mode, settings: settings, concepts: concepts,
                                          states: states, questions: questions, history: events,
                                          calendar: services.clock.calendar)

        var model = LearnHomeModel()
        model.settings = settings
        model.streak = streak
        model.concepts = concepts
        model.sources = await services.repos.sources.sources()
        model.states = states
        model.nuggetCount = await services.repos.nuggets.all().count
        model.planned = planned
        model.mode = mode
        return model
    }

    /// `.maintenance` during deal mode, `.sprint` while a sprint is active, otherwise `.daily`
    /// (00-master.md "Prototype gaps: decisions").
    static func todayMode(settings: AppSettings, now: Date) -> SessionMode {
        if let until = settings.dealModeUntil, until > now { return .maintenance }
        if let sprint = settings.sprint, sprint.until > now { return .sprint }
        return .daily
    }

    /// Enabled areas (`settings.areas`) paired with their concepts and path, in Taxonomy order. An
    /// area with no concepts yet renders locked (00-master.md: "Add a source to unlock").
    func units(now: Date) -> [(area: Area, concepts: [Concept], nodes: [PathNode])] {
        Taxonomy.areas.filter { settings.areas.contains($0.key) }.map { area in
            let domainConcepts = concepts.filter { $0.domain == area.name }
            let nodes = ProgressMath.pathNodes(domain: area.name, concepts: concepts, states: states, now: now)
            return (area, domainConcepts, nodes)
        }
    }

    /// B1's unit sub-label (invariant 2): "SOURCE AS AT <year> · CHECK CURRENCY" when any source behind
    /// `concepts` carries a currency warning, is superseded, or is past its staleness horizon. The year
    /// is the oldest such source's as-at date. nil when every source is current.
    func currencyNote(for concepts: [Concept], now: Date) -> String? {
        let ids = Set(concepts.flatMap(\.sourceIds))
        let flagged = sources.filter { s in
            ids.contains(s.id)
                && (s.currencyWarning?.isEmpty == false || s.supersededBy != nil || Staleness.isStale(s, now: now))
        }
        guard let oldest = flagged.map(\.asAt).min() else { return nil }
        let year = Calendar(identifier: .gregorian).component(.year, from: oldest)
        return "SOURCE AS AT \(year) · CHECK CURRENCY"
    }

    /// Concepts with no practice-area domain (nugget/practice concepts, §5.1 "areaKey nil"), grouped
    /// into one "Your notes" path, when any exist.
    func nuggetNodes(now: Date) -> [PathNode] {
        let domains = Set(concepts.filter { Taxonomy.areaKey(forDomain: $0.domain) == nil }.map(\.domain))
        return domains.sorted().flatMap { ProgressMath.pathNodes(domain: $0, concepts: concepts, states: states, now: now) }
    }

    /// Up to 5 active questions covering any of `conceptIds` (B1's node-tap "Practise this topic").
    static func items(forConceptIds conceptIds: [String], services: AppServices) async -> [SessionItem] {
        // Invariant 2 / §10: stale (paused) and retired concepts are never served, same as the planner.
        let unservable = Set(await services.repos.concepts.all()
            .filter { $0.status == .stale || $0.status == .retired }.map(\.id))
        let idSet = Set(conceptIds).subtracting(unservable)
        let questions = await services.repos.questions.active()
        let matched = questions.filter { q in
            let ids = Set(q.conceptIds ?? [q.id])
            return q.currency.status != .stale && !ids.isDisjoint(with: idSet) && ids.isDisjoint(with: unservable)
        }
        return matched.prefix(5).map { q in SessionItem(id: q.id, question: q, block: block(for: q.format)) }
    }

    static func block(for format: QuestionFormat) -> SessionBlock {
        switch format {
        case .rule, .framework, .distinguish: return .warmUp
        case .issueSpot: return .scenario
        case .clauseClinic: return .clinic
        case .explainIt: return .explain
        }
    }
}
