import SwiftUI
import LexCore

/// F1 Weekly quests — the Quests tab's root (architecture §5.6, §11, §14). 3 deterministic
/// quests (`ProgressMath.refreshQuests`) roll from live data every time the tab opens; finishing
/// all three banks a streak freeze. **No XP, points, badges or sharing** (README invariant 4;
/// master's "Prototype gaps: decisions" drops the prototype's 4th quest and its "September
/// badge" milestone card — private milestones are deferred, PLAN §9.3/architecture §11).
struct QuestsHome: View {
    @Environment(AppServices.self) private var services
    @State private var model = QuestsHomeModel()
    @State private var loaded = false

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Quests")
        }
        .task { await load() }
    }

    @ViewBuilder private var content: some View {
        if !loaded {
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if displayQuests.isEmpty {
            emptyState
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    LexTalkRow(text: "Finish all three quests this week to bank a streak freeze.")
                    heroCard
                    questsCard
                    freezeRow
                    Text("Resets Monday")
                        .font(LexFont.meta)
                        .foregroundStyle(Color.lexTextTertiary)
                        .frame(maxWidth: .infinity, alignment: .center)
                }
                .padding(LexSpacing.gutter)
            }
            .background(Color.lexBoard)
        }
    }

    /// No quests yet (e.g. before the first weekly roll, or `-screen F1:empty`).
    private var emptyState: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                LexTalkRow(text: "No quests yet. Your three for the week will show up here.",
                           pose: .think, mascotSize: 72)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(LexSpacing.gutter)
        }
        .background(Color.lexBoard)
    }

    private var heroCard: some View {
        Card(chunky: true) {
            UnitHeaderBanner(title: "Finish all three this week",
                            subtitle: "Earn a streak freeze · \(daysLeftText)",
                            tint: .lexPurple)
        }
    }

    private var questsCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 14) {
                ForEach(Array(displayQuests.enumerated()), id: \.element.id) { index, quest in
                    HStack(spacing: 10) {
                        QuestCard(icon: quest.kind.f1Icon, label: quest.f1Label,
                                 progress: fraction(quest), isDone: quest.progress >= quest.target)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text("\(quest.progress)/\(quest.target)")
                            .font(LexFont.meta)
                            .foregroundStyle(Color.lexTextSecondary)
                    }
                    if index < displayQuests.count - 1 {
                        Rectangle().fill(Color.lexLine).frame(height: LexBorder.standard)
                    }
                }
            }
        }
    }

    private var freezeRow: some View {
        HStack(spacing: 8) {
            Text("Banked freezes").font(LexFont.meta).foregroundStyle(Color.lexTextSecondary)
            ForEach(0..<2, id: \.self) { i in
                Image(systemName: i < model.freezesBanked ? "shield.fill" : "shield")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(i < model.freezesBanked ? Color.lexBlue : Color.lexTextTertiary)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Banked freezes: \(model.freezesBanked) of 2")
    }

    private func fraction(_ q: Quest) -> Double {
        q.target <= 0 ? 1 : min(1, Double(q.progress) / Double(q.target))
    }

    /// `F1:allDone` shows every quest at target, since the demo fixtures don't naturally land
    /// there every launch (F1 card note: drive a display override from `LaunchArgs.screen`).
    private var displayQuests: [Quest] {
        if LaunchArgs.screen?.tag == "F1:empty" { return [] }
        guard isAllDoneOverride else { return model.quests }
        return model.quests.map { Quest(id: $0.id, kind: $0.kind, target: $0.target, progress: $0.target) }
    }

    private var isAllDoneOverride: Bool {
        LaunchArgs.screen?.id == "F1" && LaunchArgs.screen?.state == "allDone"
    }

    private var daysLeftText: String {
        let n = model.daysLeft(now: services.clock.now, calendar: services.clock.calendar)
        return n <= 1 ? "1 day left" : "\(n) days left"
    }

    private func load() async {
        model = await QuestsHomeModel.load(services: services)
        loaded = true
        ScreenReady.log(["F1"])
    }
}

private extension QuestKind {
    /// F1's per-quest icon (screens.md's copy list names the sessions/debrief/nugget quests).
    var f1Icon: String {
        switch self {
        case .sessions: return "flame.fill"
        case .debrief: return "mic.fill"
        case .logNugget: return "note.text"
        case .refreshFading: return "arrow.clockwise"
        case .newConcept: return "sparkles"
        }
    }
}

private extension Quest {
    var f1Label: String {
        switch kind {
        case .sessions: return "\(target) session\(target == 1 ? "" : "s") this week"
        case .debrief: return "Debrief an active matter"
        case .logNugget: return "Log \(target) knowhow nugget\(target == 1 ? "" : "s")"
        case .refreshFading: return "Refresh a cracked topic"
        case .newConcept: return "Learn a new concept"
        }
    }
}
