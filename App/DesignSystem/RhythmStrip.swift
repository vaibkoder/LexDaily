import SwiftUI

// D1 — the 12-week x 7-day activity grid on the profile (screens.md "RhythmStrip"): empty,
// level-1/level-2 activity, or paused (hatched).

struct RhythmStrip: View {
    enum Level { case empty, level1, level2, paused }

    /// 12 weeks x 7 days, row-major (each inner array is one week).
    var weeks: [[Level]]
    var spacing: CGFloat = 4

    /// Square cells that stretch to fill the width they're given (12 columns across a phone).
    var body: some View {
        HStack(spacing: spacing) {
            ForEach(Array(weeks.enumerated()), id: \.offset) { _, week in
                VStack(spacing: spacing) {
                    ForEach(Array(week.enumerated()), id: \.offset) { _, day in
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(fill(for: day))
                            .aspectRatio(1, contentMode: .fit)
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    private func fill(for level: Level) -> Color {
        switch level {
        case .empty: return .lexSurface2
        case .level1: return .lexGreen.opacity(0.45)
        case .level2: return .lexGreen
        case .paused: return .lexFaded
        }
    }
}

#Preview {
    RhythmStrip(weeks: (0..<12).map { _ in
        (0..<7).map { _ in [.empty, .level1, .level2, .paused].randomElement()! }
    })
    .padding()
}
