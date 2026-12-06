import SwiftUI

// D1 — the week-at-a-glance streak dots (screens.md "WeekStreakRow"): hit (check), paused
// /deal-mode (hatched), or current/in-progress (outlined, partial fraction).

struct WeekStreakRow: View {
    enum DayState { case hit, paused, current, empty }

    var days: [DayState]
    var labels: [String] = ["M", "T", "W", "T", "F", "S", "S"]

    var body: some View {
        HStack(spacing: 8) {
            ForEach(Array(days.enumerated()), id: \.offset) { index, state in
                VStack(spacing: 4) {
                    dot(for: state)
                    if index < labels.count {
                        Text(labels[index]).font(.system(size: 9, weight: .heavy, design: .rounded))
                            .foregroundStyle(Color.lexTextTertiary)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func dot(for state: DayState) -> some View {
        ZStack {
            switch state {
            case .hit:
                Circle().fill(Color.lexGreen)
                Image(systemName: "checkmark").font(.system(size: 10, weight: .black)).foregroundStyle(Color.lexOnColor)
            case .paused:
                Circle().fill(Color.lexSurface2)
                    .overlay(Circle().strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [3, 2])).foregroundStyle(Color.lexTextTertiary))
            case .current:
                Circle().strokeBorder(Color.lexBlue, lineWidth: 2)
            case .empty:
                Circle().fill(Color.lexSurface2)
            }
        }
        .frame(width: 26, height: 26)
    }
}

#Preview {
    WeekStreakRow(days: [.hit, .hit, .hit, .paused, .current, .empty, .empty])
        .padding()
}
