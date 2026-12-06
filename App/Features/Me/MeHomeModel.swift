import Foundation
import LexCore

/// A loaded snapshot of everything F2 (Me) renders (architecture §5.5 `ProgressMath`, §11).
/// Refreshed whenever `MeHome` reappears — repositories are the source of truth, this view has no
/// long-lived state of its own.
struct MeHomeModel {
    var settings = AppSettings()
    var streak = StreakSummary(weeks: 0, target: 5, daysThisWeek: 0, freezesBanked: 0, recentWeeks: [])
    var concepts: [Concept] = []
    var states: [String: ConceptState] = [:]
    var grid = MeFreshnessGrid()
    var coverage: [CoverageRow] = []
    var confidentlyWrong: [Question] = []
    var rhythm: [[Int]] = []
    var chainOK = true
    var ack: Acknowledgement?

    var activeConceptCount: Int { concepts.filter { $0.status == .active }.count }
    /// Concepts paused because a source went stale (invariant 2): left off the map, counted here.
    var pausedConceptCount: Int { concepts.filter { $0.status == .stale }.count }

    static func load(services: AppServices) async -> MeHomeModel {
        let now = services.clock.now
        let calendar = services.clock.calendar
        let settings = await services.repos.settings.settings()
        let concepts = await services.repos.concepts.all()
        let states = await services.repos.concepts.states()
        let events = await services.repos.events.all()
        let sessions = await services.repos.sessions.all()

        // Roll the quest week first (§11) so a missed or deal-mode week is recorded before the
        // streak reads it — otherwise Me could show a stale streak until Quests or B8 runs.
        let questState = ProgressMath.refreshQuests(await services.repos.settings.questState(),
                                                    sessions: sessions, events: events,
                                                    nuggets: await services.repos.nuggets.all(),
                                                    matters: await services.repos.matters.matters(),
                                                    settings: settings, now: now, calendar: calendar)
        await services.repos.settings.setQuestState(questState)

        var model = MeHomeModel()
        model.settings = settings
        model.streak = ProgressMath.streak(sessions: sessions, settings: settings, quests: questState,
                                           now: now, calendar: calendar)
        model.concepts = concepts
        model.states = states
        model.grid = MeFreshnessGrid.build(concepts: concepts, states: states, now: now)
        model.coverage = ProgressMath.coverage(concepts: concepts, events: events, now: now)
        model.confidentlyWrong = servable(ProgressMath.confidentlyWrong(events: events,
                                                                        questions: await services.repos.questions.active()),
                                          concepts: concepts)
        model.rhythm = ProgressMath.rhythm(sessions: sessions, weeks: 12, now: now, calendar: calendar)
        model.chainOK = await services.repos.events.verifyChain()
        model.ack = await services.repos.settings.currentAck()
        return model
    }

    /// "Practise these" must only replay servable questions (invariant 2): `questions.active()` has
    /// already dropped retired, disabled and stale-currency ones; this also drops any whose concept
    /// has since gone `.stale` or `.retired` (seeds carry no `conceptIds`: their concept id is theirs).
    static func servable(_ questions: [Question], concepts: [Concept]) -> [Question] {
        let paused = Set(concepts.filter { $0.status == .stale || $0.status == .retired }.map(\.id))
        return questions.filter { q in !(q.conceptIds ?? [q.id]).contains(where: paused.contains) }
    }

    /// A cell's concepts, stalest (lowest retrievability) first; never-reviewed concepts last.
    func concepts(in cell: MeMapCell, now: Date) -> [Concept] {
        let scheduler = FSRSScheduler()
        let group = concepts.filter { cell.conceptIds.contains($0.id) }
        return group.sorted { a, b in
            let ra = states[a.id].flatMap { scheduler.retrievability($0, at: now) } ?? 2
            let rb = states[b.id].flatMap { scheduler.retrievability($0, at: now) } ?? 2
            return ra < rb
        }
    }

    /// Distinct topics among a cell's concepts (prefills a sprint's scope from "Sprint this").
    func topics(in cell: MeMapCell) -> [String] {
        Array(Set(concepts.filter { cell.conceptIds.contains($0.id) }.map(\.topic))).sorted()
    }

    /// "Practise these" (Me's confidently-wrong card) → `SessionRunnerView`.
    static func sessionItems(for questions: [Question]) -> [SessionItem] {
        questions.map { SessionItem(id: $0.id, question: $0, block: LearnHomeModel.block(for: $0.format), probe: .confidentlyWrong) }
    }
}
