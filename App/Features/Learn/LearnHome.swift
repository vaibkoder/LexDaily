import SwiftUI
import LexCore

/// B1 Learn path — the Learn tab's root (architecture §5.6, §14): the "Today" hero session card, one
/// unit per enabled practice area (locked when it has no concepts yet), a "Your notes" unit for
/// nugget concepts, and the node-tap "Practise this topic" sheet. No tab root reaches B2/B3/B8/B9, so
/// this view also stands in for `ScreenHost` on those four (`-screen`), and kicks off `-autoplay`.
struct LearnHome: View {
    @Environment(AppServices.self) private var services
    @State private var model = LearnHomeModel()
    @State private var loaded = false
    @State private var selection: LearnNodeSelection?
    @State private var runnerConfig: LearnRunnerConfig?
    @State private var pushLibrary = false
    @State private var directScreen: LearnDirectScreen?

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Learn")
                .navigationDestination(isPresented: $pushLibrary) { LibraryHome() }
        }
        .task { await load() }
        .sheet(item: $selection) { sel in
            LearnTopicSheet(node: sel.node, onPractice: { startPractice(sel.node) })
        }
        .fullScreenCover(item: $runnerConfig) { cfg in
            SessionRunnerView(items: cfg.items, mode: cfg.mode, onExit: {
                runnerConfig = nil
                Task { await load() }
            })
        }
        .fullScreenCover(item: $directScreen) { screen in
            directScreenView(screen)
        }
    }

    @ViewBuilder private var content: some View {
        if !loaded {
            LexLoadingView(message: "Loading your path…")
        } else {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        AckBanner()
                        headerRow
                        todayCard
                        unitsList
                        Color.clear.frame(height: 1).id("learn-end")
                    }
                    .padding(LexSpacing.gutter)
                    // Sized to exactly this VStack, so it scrolls with the content and covers any
                    // content height with no seam — see `LexHomeBackdrop`.
                    .background(LexHomeBackdrop())
                }
                .background(Color.lexBoard)
                .task { await scrollForScreenArg(proxy) }
            }
        }
    }

    /// Unlocked units first (numbered), then "Your notes", then the locked areas — one compact row
    /// when there are several.
    @ViewBuilder private var unitsList: some View {
        let now = services.clock.now
        let units = model.units(now: now)
        let open = units.filter { !$0.nodes.isEmpty }
        let locked = units.filter { $0.nodes.isEmpty }.map(\.area)
        ForEach(Array(open.enumerated()), id: \.element.area.key) { index, unit in
            LearnUnitSection(area: unit.area, concepts: unit.concepts, nodes: unit.nodes, unitNumber: index + 1,
                             currencyNote: model.currencyNote(for: unit.concepts, now: now),
                             showsMascot: index == 0, onLocked: { pushLibrary = true }, onTapNode: select)
                .id("unit-\(index + 1)")
        }
        notesUnit(number: open.count + 1)
        if locked.count >= 2 {
            LearnLockedUnitsRow(areas: locked, onTap: { pushLibrary = true })
        } else if let area = locked.first {
            LearnUnitSection(area: area, concepts: [], nodes: [], onLocked: { pushLibrary = true }, onTapNode: select)
        }
    }

    @ViewBuilder private func notesUnit(number: Int) -> some View {
        let nodes = model.nuggetNodes(now: services.clock.now)
        if !nodes.isEmpty {
            LearnUnitSection(area: Area(key: "notes", name: "Your notes", core: false, icon: "note.text", color: "purple"),
                             concepts: [], nodes: nodes, unitNumber: number, onLocked: {}, onTapNode: select)
        }
    }

    private var headerRow: some View {
        HStack(spacing: 18) {
            Badge("SG", tint: .lexBlueText, tintLight: .lexBlueLight)
                .accessibilityLabel("Jurisdiction: Singapore")
            StreakFlame(days: model.streak.weeks, style: .small)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(model.streak.weeks) week streak")
            HStack(spacing: 4) {
                Image(systemName: "shield.fill").font(.system(size: 12)).foregroundStyle(Color.lexBlue)
                Text("\(model.streak.freezesBanked)").font(LexFont.body).foregroundStyle(Color.lexText)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(model.streak.freezesBanked) streak freezes")
            HStack(spacing: 4) {
                Image(systemName: "note.text").font(.system(size: 12)).foregroundStyle(Color.lexPurple)
                Text("\(model.nuggetCount)").font(LexFont.body).foregroundStyle(Color.lexText)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(model.nuggetCount) knowhow notes")
            Spacer(minLength: 0)
        }
    }

    /// What today's plan leans on: the sprint or deal mode when one is running, else the mix.
    private var focusText: String {
        let now = services.clock.now
        switch LearnHomeModel.todayMode(settings: model.settings, now: now) {
        case .maintenance: return "deal mode, light touch"
        case .sprint:
            let areaName = model.settings.sprint.flatMap { s in Taxonomy.areas.first { $0.key == s.domain }?.name }
            return "sprint: \(areaName ?? "your sprint area")"
        case .daily: return "mixed across your areas"
        }
    }

    private var todayCard: some View {
        // The prototype's `.today`: solid green hero, 5pt chunky shadow, white "Start" button.
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Today's session").font(LexFont.heading)
                    Text("\(model.todayMinutes) min · \(model.planned.count) items · \(focusText)")
                        .font(LexFont.body)
                        .opacity(0.92)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Image(systemName: "bolt.fill")
                    .font(.system(size: 24, weight: .black))
                    .accessibilityHidden(true)
            }
            .foregroundStyle(Color.lexOnColor)
            Button("Start") { runnerConfig = LearnRunnerConfig(items: nil, mode: model.mode) }
                .buttonStyle(.chunky(.onGreen))
                .accessibilityHint("Starts today's session")
        }
        .padding(EdgeInsets(top: 14, leading: 16, bottom: 14, trailing: 16))
        .background(Color.lexGreen, in: RoundedRectangle(cornerRadius: LexRadius.xl, style: .continuous))
        .background(
            RoundedRectangle(cornerRadius: LexRadius.xl, style: .continuous)
                .fill(Color.lexGreenDark)
                .offset(y: LexChunkyOffset.hero)
        )
        .padding(.bottom, LexChunkyOffset.hero)
    }

    // MARK: - Actions

    private func select(_ node: PathNode) {
        selection = LearnNodeSelection(node: node)
    }

    private func startPractice(_ node: PathNode) {
        selection = nil
        Task {
            let items = await LearnHomeModel.items(forConceptIds: node.conceptIds, services: services)
            runnerConfig = LearnRunnerConfig(items: items, mode: .daily)
        }
    }

    // MARK: - Load + `-screen` / `-autoplay`

    private func load() async {
        model = await LearnHomeModel.load(services: services)
        loaded = true
        // Only the plain "B1" state is ready right away; "B1:node" logs itself once the sheet opens
        // (below), and B2/B3/B8/B9 log from the view they route to.
        if LaunchArgs.screen?.id == "B1", LaunchArgs.screen?.state == nil {
            ScreenReady.log(["B1"])
        }
        await handleScreenArg()
    }

    private func handleScreenArg() async {
        if LaunchArgs.autoplay {
            runnerConfig = LearnRunnerConfig(items: nil, mode: model.mode)
            return
        }
        guard let screen = LaunchArgs.screen else { return }
        switch screen.id {
        case "B1":
            if screen.state == "node", let node = firstNode() { select(node) }
        case "B2":
            if let item = await firstItem(formats: [.rule, .framework]) { directScreen = .recall(item) }
        case "B3":
            if let item = await firstItem(formats: [.distinguish], needsOptions: true) { directScreen = .distinguish(item) }
        case "B8":
            directScreen = .complete(SessionSummary(conceptsTouched: 9, freshnessDeltaPercent: 14,
                                                    keyPointsPercent: 82, timeText: "12m", confidentlyWrongCount: 1))
        case "B9":
            directScreen = .streak(model.streak)
        default:
            break
        }
    }

    /// `-screen B1:unit<N>` / `B1:expanded` scroll to a unit's banner, `B1:end` to the bottom of the
    /// path, `B1:scrolled` partway down the path (screenshots can't scroll) — RD1 uses the last one
    /// to verify the backdrop through the lower, denser part of the path.
    private func scrollForScreenArg(_ proxy: ScrollViewProxy) async {
        guard LaunchArgs.isScreen("B1"), let state = LaunchArgs.screen?.state else { return }
        try? await Task.sleep(nanoseconds: 300_000_000)
        if state == "end" {
            proxy.scrollTo("learn-end", anchor: .bottom)
        } else if state == "scrolled" {
            proxy.scrollTo("learn-end", anchor: .center)
        } else if state.hasPrefix("unit") {
            proxy.scrollTo("unit-\(state.dropFirst(4))", anchor: .top)
        } else if state == "expanded" {
            proxy.scrollTo("unit-1", anchor: .top)
        }
        if state != "node" { ScreenReady.log(["B1"]) }
    }

    private func firstNode() -> PathNode? {
        for unit in model.units(now: services.clock.now) where !unit.nodes.isEmpty { return unit.nodes.first }
        return model.nuggetNodes(now: services.clock.now).first
    }

    private func firstItem(formats: [QuestionFormat], needsOptions: Bool = false) async -> SessionItem? {
        let questions = await services.repos.questions.all()
        guard let q = questions.first(where: { q in
            formats.contains(q.format) && (q.origin ?? .seed) == .seed && (!needsOptions || q.options?.isEmpty == false)
        }) else { return nil }
        return SessionItem(id: q.id, question: q, block: LearnHomeModel.block(for: q.format))
    }

    @ViewBuilder
    private func directScreenView(_ screen: LearnDirectScreen) -> some View {
        switch screen {
        case .recall(let item):
            ScrollView { RecallView(item: item, onDone: { _ in }).padding(LexSpacing.gutter) }
                .background(Color.lexBackground)
        case .distinguish(let item):
            ScrollView { DistinguishView(item: item, onDone: { _ in }).padding(LexSpacing.gutter) }
                .background(Color.lexBackground)
        case .complete(let summary):
            SessionCompleteView(summary: summary, onContinue: { directScreen = nil })
        case .streak(let streak):
            StreakView(streak: streak, onContinue: { directScreen = nil })
        }
    }
}

/// `.sheet(item:)` wrapper — `PathNode` isn't `Identifiable`.
private struct LearnNodeSelection: Identifiable {
    let id = UUID()
    let node: PathNode
}

/// `.fullScreenCover(item:)` wrapper for a session to run.
private struct LearnRunnerConfig: Identifiable {
    let id = UUID()
    let items: [SessionItem]?
    let mode: SessionMode
}

/// The B2/B3/B8/B9 states reached via `-screen`, hosted directly by `LearnHome` since no tab root
/// otherwise owns them (architecture §14 — the B4–B7 equivalent of `ScreenHost`).
private enum LearnDirectScreen: Identifiable {
    case recall(SessionItem)
    case distinguish(SessionItem)
    case complete(SessionSummary)
    case streak(StreakSummary)

    var id: String {
        switch self {
        case .recall: return "B2"
        case .distinguish: return "B3"
        case .complete: return "B8"
        case .streak: return "B9"
        }
    }
}
