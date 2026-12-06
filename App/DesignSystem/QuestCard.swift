import SwiftUI

// D1 — a weekly quest row (screens.md F1): icon, label, ProgressBar + status — done (green
// check, full bar) vs in-progress (gold/neutral, partial bar). Quests reward habits with a
// streak freeze, never points (README "private by default" spirit: no leaderboards either).

struct QuestCard: View {
    var icon: String
    var label: String
    var progress: Double
    var isDone: Bool

    var body: some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: LexRadius.xs, style: .continuous)
                    .fill(isDone ? Color.lexGreenLight : Color.lexGoldLight)
                Image(systemName: isDone ? "checkmark" : icon)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(isDone ? Color.lexGreenText : Color.lexGoldText)
            }
            .frame(width: 30, height: 30)

            VStack(alignment: .leading, spacing: 4) {
                Text(label).font(LexFont.body).foregroundStyle(Color.lexText)
                ProgressBar(progress: progress, tint: isDone ? .lexGreen : .lexGold)
            }
        }
    }
}

#Preview {
    VStack(spacing: 10) {
        QuestCard(icon: "book.fill", label: "Log 2 nuggets", progress: 1, isDone: true)
        QuestCard(icon: "flame.fill", label: "3 sessions this week", progress: 0.66, isDone: false)
    }
    .padding()
}
