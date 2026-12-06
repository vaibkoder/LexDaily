import SwiftUI
import LexCore

/// The weekly-streak celebration (B9, architecture §5.6, §11): the big flame, a 6-week
/// `WeekStreakRow` and the streak-freeze count. Shown once a day, right after B8.
struct StreakView: View {
    let streak: StreakSummary
    var onContinue: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            Spacer(minLength: 8)
            StreakFlame(days: streak.weeks, style: .large)
            Text("\(streak.weeks) week streak!").font(LexFont.hero).foregroundStyle(Color.lexText)
            Text("That's \(streak.weeks) week\(streak.weeks == 1 ? "" : "s") running at your \(streak.target)-a-week target.")
                .font(LexFont.body)
                .foregroundStyle(Color.lexTextSecondary)
                .multilineTextAlignment(.center)
            Card(chunky: true) {
                VStack(alignment: .leading, spacing: 10) {
                    WeekStreakRow(days: rowDays, labels: Array(repeating: "", count: rowDays.count))
                    Text("Deal mode weeks are paused, not broken.")
                        .font(LexFont.meta)
                        .foregroundStyle(Color.lexTextTertiary)
                }
            }
            Pill("\(streak.freezesBanked) streak freeze", icon: "shield.fill")
            Spacer()
            Button("Continue", action: onContinue).buttonStyle(.chunky(.blue))
        }
        .padding(LexSpacing.gutter)
        .background(Color.lexBackground)
        .onAppear { ScreenReady.log(["B9"]) }
    }

    /// Maps §11's `WeekState` onto the design system's `WeekStreakRow.DayState` (one cell per week,
    /// not per day — the shared component's day labels are blanked out above).
    private var rowDays: [WeekStreakRow.DayState] {
        Array(streak.recentWeeks.suffix(6)).map { state in
            switch state {
            case .hit, .frozen: return .hit
            case .paused: return .paused
            case .inProgress: return .current
            case .missed: return .empty
            }
        }
    }
}
