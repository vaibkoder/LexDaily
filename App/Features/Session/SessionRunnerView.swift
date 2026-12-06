import SwiftUI
import LexCore

/// The session-time budgets (architecture §10). `SessionPlanner`'s own constants aren't public, so
/// the runner (which only needs the top-level number for the clock and the hard stop) keeps its own.
private enum SessionBudget {
    static func seconds(for mode: SessionMode) -> Int {
        switch mode {
        case .daily: return 900
        case .sprint: return 1_200
        case .maintenance: return 300
        }
    }
}

/// Runs a session (architecture §5.6, §10): plans today's items with `SessionPlanner.plan`, or runs a
/// given list (e.g. B1's "Practise this topic"), switches into the five format views, applies the
/// 15-minute hard stop, and logs every outcome through `SessionEngine`. Reaches `SessionCompleteView`
/// (B8), then — once a day — `StreakView` (B9). Drives itself end-to-end under `-autoplay`, without
/// rendering any format view.
struct SessionRunnerView: View {
    let items: [SessionItem]?
    let mode: SessionMode
    var onExit: () -> Void = {}

    @Environment(AppServices.self) private var services
    @State private var phase: Phase = .loading
    @State private var planned: [SessionItem] = []
    @State private var index = 0
    @State private var itemShownAt = Date()
    @State private var sessionStartedAt = Date()
    @State private var elapsed: TimeInterval = 0
    @State private var sessionId: UUID?
    @State private var stats = SessionStats()
    @State private var showExitConfirm = false
    @State private var summary: SessionSummary?
    @State private var streak: StreakSummary?
    /// Items whose outcome has already been taken: a second `onDone` for the same item is ignored, so
    /// FSRS is applied and the event logged exactly once.
    @State private var handledIndices: Set<Int> = []

    private enum Phase: Equatable { case loading, empty, running, complete, streak }

    var body: some View {
        Group {
            switch phase {
            case .loading:
                LexLoadingView(message: "Picking today's items…")
                    .background(Color.lexBackground)
            case .empty:
                nothingDueBody
            case .running:
                runningBody
            case .complete:
                if let summary {
                    SessionCompleteView(summary: summary, onContinue: afterComplete)
                }
            case .streak:
                StreakView(streak: streak ?? emptyStreak, onContinue: onExit)
            }
        }
        .task { await start() }
        .task(id: phase) { await tick() }
    }

    private var runningBody: some View {
        VStack(spacing: 0) {
            TopBar(leading: .close, onLeading: { showExitConfirm = true },
                  progress: planned.isEmpty ? 0 : Double(index + 1) / Double(planned.count),
                  clockText: clockText)
                .padding(.horizontal, LexSpacing.gutter)
                .padding(.top, LexSpacing.sm)
            if index < planned.count {
                let item = planned[index]
                Group {
                    if Self.ownsScroll(item.question.format) {
                        // Free-text views pin their Check/Continue bar, so they scroll and pad themselves.
                        formatView(for: item)
                    } else {
                        ScrollView {
                            formatView(for: item)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(LexSpacing.gutter)
                        }
                    }
                }
                .frame(maxHeight: .infinity)
                .id("\(index)-\(item.id)")   // fresh view state per item: no confidence/ticks/text bleed
            }
        }
        .background(Color.lexBackground)
        .confirmationDialog("End this session?", isPresented: $showExitConfirm, titleVisibility: .visible) {
            Button("End session", role: .destructive) { onExit() }
            Button("Keep going", role: .cancel) {}
        }
    }

    /// An empty plan records no session (no streak credit, §11).
    private var nothingDueBody: some View {
        VStack(spacing: LexSpacing.lg) {
            Spacer()
            LexMascot(pose: .think)
            Text("Nothing due").font(LexFont.heading).foregroundStyle(Color.lexText)
            Text("Add a source or come back tomorrow.")
                .font(LexFont.body).foregroundStyle(Color.lexTextSecondary)
                .multilineTextAlignment(.center)
            Spacer()
            Button("Done", action: onExit).buttonStyle(.chunky(.blue))
        }
        .padding(LexSpacing.gutter)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.lexBackground)
    }

    private static func ownsScroll(_ format: QuestionFormat) -> Bool {
        [.issueSpot, .clauseClinic, .explainIt].contains(format)
    }

    @ViewBuilder
    private func formatView(for item: SessionItem) -> some View {
        switch item.question.format {
        case .issueSpot:
            IssueSpotView(item: item, onDone: { handle($0, for: item) })
        case .clauseClinic:
            ClauseClinicView(item: item, onDone: { handle($0, for: item) })
        case .explainIt:
            ExplainItView(item: item, onDone: { handle($0, for: item) })
        case .distinguish:
            if let options = item.question.options, !options.isEmpty {
                DistinguishView(item: item, onDone: { handle($0, for: item) })
            } else {
                RecallView(item: item, onDone: { handle($0, for: item) })
            }
        case .rule, .framework:
            RecallView(item: item, onDone: { handle($0, for: item) })
        }
    }

    private var clockText: String {
        let remaining = max(0, SessionBudget.seconds(for: mode) - Int(elapsed))
        return String(format: "%02d:%02d", remaining / 60, remaining % 60)
    }

    private var emptyStreak: StreakSummary {
        StreakSummary(weeks: 0, target: 5, daysThisWeek: 0, freezesBanked: 0, recentWeeks: [])
    }

    // MARK: - Lifecycle

    private func start() async {
        guard phase == .loading else { return }
        // Invariant 2: pause concepts from stale sources before planning (the planner skips `.stale`).
        await LibraryMaintenance.applyStaleness(services.repos, now: services.clock.now)
        if LaunchArgs.autoplay {
            await runAutoplay()
            return
        }
        let settings = await services.repos.settings.settings()
        let list: [SessionItem]
        if let items {
            list = items
        } else {
            list = SessionPlanner.plan(now: services.clock.now, mode: mode, settings: settings,
                                       concepts: await services.repos.concepts.all(),
                                       states: await services.repos.concepts.states(),
                                       questions: await services.repos.questions.active(),
                                       history: await services.repos.events.all(),
                                       calendar: services.clock.calendar)
        }
        planned = list
        guard !list.isEmpty else {
            NSLog("[Runner] empty plan: no session recorded")
            phase = .empty
            return
        }
        sessionStartedAt = services.clock.now
        itemShownAt = sessionStartedAt
        sessionId = await services.repos.sessions.start(mode: mode, at: sessionStartedAt).id
        phase = .running
    }

    /// The countdown clock; restarted (and stopped) automatically whenever `phase` changes.
    private func tick() async {
        guard phase == .running else { return }
        while !Task.isCancelled, phase == .running {
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            guard !Task.isCancelled, phase == .running else { break }
            elapsed = services.clock.now.timeIntervalSince(sessionStartedAt)
        }
    }

    private func handle(_ outcome: ItemOutcome, for item: SessionItem) {
        guard let sid = sessionId, phase == .running, index < planned.count, planned[index].id == item.id,
              !handledIndices.contains(index) else { return }
        handledIndices.insert(index)
        let answeredAt = services.clock.now
        let shown = itemShownAt
        Task {
            stats = await SessionEngine.process(item, outcome: outcome, shownAt: shown, answeredAt: answeredAt,
                                                sessionId: sid, services: services, stats: stats)
            advance()
        }
    }

    /// The 15-minute hard stop (§10): finishes the current item, then goes to B8 — never mid-item.
    private func advance() {
        let overBudget = elapsed >= Double(SessionBudget.seconds(for: mode))
        if overBudget || index + 1 >= planned.count {
            Task { await complete() }
        } else {
            index += 1
            itemShownAt = services.clock.now
        }
    }

    private func complete() async {
        guard let sid = sessionId else { onExit(); return }
        let ids = Array(planned.prefix(index + 1).map(\.id))
        await SessionEngine.finishSession(id: sid, questionIds: ids, services: services)
        summary = SessionSummary(conceptsTouched: stats.conceptsTouched.count,
                                 freshnessDeltaPercent: stats.freshnessDeltaPercent,
                                 keyPointsPercent: stats.keyPointsPercent,
                                 timeText: formatMinutes(elapsed), confidentlyWrongCount: stats.confidentlyWrong)
        streak = await loadStreak()
        phase = .complete
    }

    private func afterComplete() {
        if shouldShowStreak() {
            markStreakShownToday()
            phase = .streak
        } else {
            onExit()
        }
    }

    private func loadStreak() async -> StreakSummary {
        ProgressMath.streak(sessions: await services.repos.sessions.all(),
                            settings: await services.repos.settings.settings(),
                            quests: await services.repos.settings.questState()
                                ?? QuestState(weekStart: services.clock.now, quests: []),
                            now: services.clock.now, calendar: services.clock.calendar)
    }

    private func formatMinutes(_ seconds: TimeInterval) -> String {
        let m = Int(seconds) / 60
        return m < 1 ? "<1m" : "\(m)m"
    }

    // MARK: - "Once a day" B9 gate

    private func shouldShowStreak() -> Bool {
        UserDefaults.standard.string(forKey: "lex.streakShownDay") != todayKey()
    }

    private func markStreakShownToday() {
        UserDefaults.standard.set(todayKey(), forKey: "lex.streakShownDay")
    }

    private func todayKey() -> String {
        let c = services.clock.calendar.dateComponents([.year, .month, .day], from: services.clock.now)
        return "\(c.year ?? 0)-\(c.month ?? 0)-\(c.day ?? 0)"
    }

    // MARK: - `-autoplay`

    private func runAutoplay() async {
        let settings = await services.repos.settings.settings()
        let now = services.clock.now
        let list: [SessionItem]
        if let items {
            list = items
        } else {
            list = SessionPlanner.plan(now: now, mode: mode, settings: settings,
                                       concepts: await services.repos.concepts.all(),
                                       states: await services.repos.concepts.states(),
                                       questions: await services.repos.questions.active(),
                                       history: await services.repos.events.all(),
                                       calendar: services.clock.calendar)
        }
        planned = list
        guard !list.isEmpty else { phase = .empty; return }   // no session record, no streak credit
        let before = await services.repos.events.all().count
        let sid = await services.repos.sessions.start(mode: mode, at: now).id
        sessionId = sid

        var running = SessionStats()
        for item in list {
            let shown = services.clock.now
            let outcome = SessionEngine.autoplayOutcome(for: item)
            let answered = shown.addingTimeInterval(Double(outcome.activeSeconds))
            running = await SessionEngine.process(item, outcome: outcome, shownAt: shown, answeredAt: answered,
                                                  sessionId: sid, services: services, stats: running)
        }
        stats = running
        await SessionEngine.finishSession(id: sid, questionIds: list.map(\.id), services: services)

        let after = await services.repos.events.all().count
        let chain = await services.repos.events.verifyChain()
        NSLog("[Runner] events before=%d after=%d chain=%@", before, after, chain ? "true" : "false")

        summary = SessionSummary(conceptsTouched: running.conceptsTouched.count,
                                 freshnessDeltaPercent: running.freshnessDeltaPercent,
                                 keyPointsPercent: running.keyPointsPercent,
                                 timeText: formatMinutes(Double(list.count * 5)), confidentlyWrongCount: running.confidentlyWrong)
        streak = await loadStreak()
        phase = .complete
    }
}
