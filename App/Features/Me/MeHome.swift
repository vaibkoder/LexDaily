import SwiftUI
import LexCore

/// F2 Me — the Me tab's root (architecture §5.6, §14): private stats, the freshness map, coverage,
/// confidently-wrong, the 12-week rhythm strip, integrity/acknowledgement status, and the nav rows to
/// Library, Settings, Sprint (F3) and Deal mode (F4). Keeps consuming `route == .library`/`.settings`
/// (pushing `LibraryHome`/`SettingsHome`) from the W0c stub it replaces.
struct MeHome: View {
    @Environment(AppServices.self) private var services
    @State private var path: [MeDestination] = []
    @State private var model = MeHomeModel()
    @State private var tileSelection: MeMapCell?
    @State private var runnerConfig: MeRunnerConfig?
    /// `-screen` jumps run once per launch, not every time Me reappears (e.g. popping back from F3).
    @State private var handledScreenArg = false

    var body: some View {
        NavigationStack(path: $path) {
            ScrollViewReader { proxy in
                scrollContent
                    .background(Color.lexBoard)
                    .navigationTitle("Me")
                    .navigationDestination(for: MeDestination.self) { destination in
                        switch destination {
                        case .library: LibraryHome()
                        case .settings: SettingsHome()
                        case .sprint(let prefill): SprintView(prefill: prefill)
                        case .dealMode: DealModeView()
                        case .vet: VetHome()
                        }
                    }
                    .task { await load(scrollTo: proxy) }
            }
        }
        .onAppear { consume(services.route) }
        .onChange(of: services.route) { _, route in consume(route) }
        .sheet(item: $tileSelection) { cell in
            MeTileSheet(cell: cell, concepts: model.concepts(in: cell, now: services.clock.now),
                       onSprintThis: { startSprint(from: cell) })
        }
        .fullScreenCover(item: $runnerConfig) { cfg in
            SessionRunnerView(items: cfg.items, mode: .daily, onExit: {
                runnerConfig = nil
                Task { await load(scrollTo: nil) }
            })
        }
    }

    private var scrollContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: LexSpacing.xl) {
                headerRow
                LexTalkRow(text: "Here's where things stand.", pose: .think)
                MeStatsSection(streak: model.streak, activeConcepts: model.activeConceptCount,
                              confidentlyWrongCount: model.confidentlyWrong.count)
                MeFreshnessSection(grid: model.grid, pausedCount: model.pausedConceptCount,
                                   onTapCell: { tileSelection = $0 })
                    .id("freshness")
                MeCoverageSection(rows: model.coverage)
                MeConfidentlyWrongSection(count: model.confidentlyWrong.count, onPractise: practiseConfidentlyWrong)
                    .id("wrong")
                MeRhythmSection(rhythm: model.rhythm)
                if !model.chainOK {
                    WarnBox(text: "Something doesn't add up in your review history. Nothing you see is affected, but flag this if it keeps happening.")
                }
                ackStatusLine
                navRows
            }
            .padding(LexSpacing.gutter)
        }
    }

    private var headerRow: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle().fill(Color.lexBlueLight)
                Image(systemName: "person.fill").foregroundStyle(Color.lexBlueText)
            }
            .frame(width: 40, height: 40)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("You").font(LexFont.heading).foregroundStyle(Color.lexText)
                HStack(spacing: 4) {
                    Image(systemName: "lock.fill").font(.system(size: 10, weight: .bold))
                    Text("Only you can see this")
                }
                .font(LexFont.meta)
                .foregroundStyle(Color.lexTextTertiary)
            }
            Spacer(minLength: 0)
        }
    }

    private var ackStatusLine: some View {
        let status = AcknowledgementStatus.compute(ack: model.ack, now: services.clock.now)
        return HStack(alignment: .top, spacing: 6) {
            Image(systemName: status.needsWarning ? "exclamationmark.circle.fill" : "checkmark.seal.fill")
                .font(.system(size: 12, weight: .bold))
                .accessibilityHidden(true)
            Text(status.message)
        }
        .font(LexFont.meta)
        .foregroundStyle(status.needsWarning ? Color.lexGoldText : Color.lexTextTertiary)
    }

    private var navRows: some View {
        Card {
            VStack(spacing: 0) {
                ListRow(label: "Library", action: { path = [.library] })
                ListRow(label: "Settings", action: { path = [.settings] })
                ListRow(label: "Sprint for a matter", value: model.settings.sprint != nil ? "Active" : nil,
                       action: { path = [.sprint(nil)] })
                ListRow(label: "Deal mode", value: isDealModeActive ? "Active" : nil, action: { path = [.dealMode] })
                VStack(alignment: .leading, spacing: 0) {
                    ListRow(label: "Vet questions", action: { path = [.vet] })
                    Text("Approve, flag or reject questions · export for updates")
                        .font(LexFont.meta).foregroundStyle(Color.lexTextTertiary)
                        .padding(.vertical, 6)
                }
            }
        }
    }

    private var isDealModeActive: Bool {
        guard let until = model.settings.dealModeUntil else { return false }
        return until > services.clock.now
    }

    // MARK: - Actions

    private func practiseConfidentlyWrong() {
        runnerConfig = MeRunnerConfig(items: MeHomeModel.sessionItems(for: model.confidentlyWrong))
    }

    private func startSprint(from cell: MeMapCell) {
        tileSelection = nil
        let domain = Taxonomy.areaKey(forDomain: cell.law) ?? cell.law
        path.append(.sprint(SprintPrefill(domain: domain, topics: model.topics(in: cell))))
    }

    /// Consumes `route == .library`/`.settings` (architecture §5.6, the W0c contract this view keeps).
    private func consume(_ route: AppRoute?) {
        switch route {
        case .library: path = [.library]
        case .settings: path = [.settings]
        default: return
        }
        services.route = nil
    }

    // MARK: - Load + `-screen F2…F4` jumps (architecture §14)

    private func load(scrollTo proxy: ScrollViewProxy?) async {
        var loaded = await MeHomeModel.load(services: services)
        // `-screen F2:empty`: the no-confidently-wrong empty state (display-only).
        if LaunchArgs.screen?.tag == "F2:empty" { loaded.confidentlyWrong = [] }
        model = loaded
        guard !handledScreenArg else { return }
        handledScreenArg = true
        await handleScreenArg(proxy: proxy)
    }

    private func handleScreenArg(proxy: ScrollViewProxy?) async {
        guard let screen = LaunchArgs.screen else { return }
        switch screen.id {
        case "F2":
            if screen.state == "scrolled" || screen.state == "empty" {
                try? await Task.sleep(for: .milliseconds(300))
                withAnimation { proxy?.scrollTo(screen.state == "empty" ? "wrong" : "freshness", anchor: .top) }
            } else if screen.state == "tile" {
                tileSelection = model.grid.cells.first
            }
            ScreenReady.log(["F2"])
        case "F3":
            path = [.sprint(nil)]
        case "F4":
            path = [.dealMode]
        case "VET":
            path = [.vet]
        default:
            break
        }
    }
}

/// Prefills F3 from a freshness-map tile's "Sprint this" (a Taxonomy area key + its topics).
struct SprintPrefill: Hashable {
    var domain: String
    var topics: [String]
}

enum MeDestination: Hashable {
    case library, settings
    case sprint(SprintPrefill?)
    case dealMode
    case vet
}

/// `.fullScreenCover(item:)` wrapper for "Practise these" (confidently-wrong, always `.daily` mode).
private struct MeRunnerConfig: Identifiable {
    let id = UUID()
    let items: [SessionItem]
}
