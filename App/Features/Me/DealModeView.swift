import SwiftUI
import LexCore

/// F4 Deal mode — a pre-declared pause for closings (architecture §5.1 `AppSettings.dealModeUntil`,
/// §11, §12). Freezes the streak and skips the daily reminder for the period; the Friday debrief
/// keeps going unless turned off in Settings. Pushed from Me; pushed roots never create a
/// `NavigationStack`.
struct DealModeView: View {
    @Environment(AppServices.self) private var services

    @State private var reason = "Signing & closing"
    @State private var until = Date()
    @State private var activeUntil: Date?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: LexSpacing.lg) {
                LexTalkRow(text: "Heads down? I'll hold your streak.", pose: .think)
                if let activeUntil {
                    activeCard(until: activeUntil)
                } else {
                    setupCard
                }
                explainer
                Button(activeUntil == nil ? "Pause until \(Self.dateLabel(until))" : "End deal mode") {
                    if activeUntil == nil { start() } else { end() }
                }
                .buttonStyle(.chunky(activeUntil == nil ? .blue : .red))
            }
            .padding(LexSpacing.gutter)
        }
        .background(Color.lexBoard)
        .navigationTitle("Deal mode")
        .task { await load() }
        .screenReady("F4")
    }

    // MARK: - Sections

    private var setupCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Reason").font(LexFont.body).foregroundStyle(Color.lexText)
                    Spacer()
                    TextField("Signing & closing", text: $reason)
                        .font(LexFont.body)
                        .foregroundStyle(Color.lexTextSecondary)
                        .multilineTextAlignment(.trailing)
                }
                Rectangle().fill(Color.lexLine).frame(height: LexBorder.standard)
                HStack {
                    Text("Until").font(LexFont.body).foregroundStyle(Color.lexText)
                    Spacer()
                    DatePicker("Until", selection: $until, in: services.clock.now..., displayedComponents: .date)
                        .labelsHidden()
                }
            }
        }
    }

    private func activeCard(until: Date) -> some View {
        Card(chunky: true) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Deal mode is on").font(LexFont.heading).foregroundStyle(Color.lexText)
                Text("\(reason) · until \(Self.dateLabel(until))")
                    .font(LexFont.body).foregroundStyle(Color.lexTextSecondary)
            }
        }
    }

    private var explainer: some View {
        WarnBox(text: "Your streak is frozen and daily reminders are paused. You can still do an optional 5-minute maintenance session, and your Friday debrief keeps going unless you turn it off in Settings.")
    }

    // MARK: - Load + `-screen F4:active` (display-only override; doesn't touch settings)

    private func load() async {
        let settings = await services.repos.settings.settings()
        until = services.clock.calendar.date(byAdding: .day, value: 7, to: services.clock.now) ?? services.clock.now
        if let real = settings.dealModeUntil, real > services.clock.now {
            activeUntil = real
        } else if LaunchArgs.screen?.tag == "F4:active" {
            activeUntil = services.clock.now.addingTimeInterval(7 * 86_400)
        }
    }

    // MARK: - Actions

    private func start() {
        let endDate = until
        Task {
            await services.repos.settings.update { $0.dealModeUntil = endDate }
            await addPausedWeekIfNeeded()
            // §12: the daily reminder stops now, not at the next launch.
            await ReminderScheduling.sync(services)
            activeUntil = endDate
        }
    }

    private func end() {
        Task {
            await services.repos.settings.update { $0.dealModeUntil = nil }
            await ReminderScheduling.sync(services)
            activeUntil = nil
        }
    }

    /// Architecture §11: on start, add the current week's start to `QuestState.pausedWeeks` (unless
    /// it's already there), so `refreshQuests`/`streak` don't treat this week as a miss.
    private func addPausedWeekIfNeeded() async {
        let calendar = services.clock.calendar
        let now = services.clock.now
        guard let weekStart = calendar.dateInterval(of: .weekOfYear, for: now)?.start else { return }
        var state = await services.repos.settings.questState() ?? QuestState(weekStart: weekStart, quests: [])
        if !state.pausedWeeks.contains(where: { calendar.isDate($0, inSameDayAs: weekStart) }) {
            state.pausedWeeks.append(weekStart)
            await services.repos.settings.setQuestState(state)
        }
    }

    private static func dateLabel(_ date: Date) -> String {
        date.formatted(.dateTime.day().month(.abbreviated))
    }
}
