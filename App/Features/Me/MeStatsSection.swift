import SwiftUI
import LexCore

/// F2's 2×2 stat grid: week streak, sessions this week / target, active concepts, confidently wrong.
struct MeStatsSection: View {
    var streak: StreakSummary
    var activeConcepts: Int
    var confidentlyWrongCount: Int

    @Environment(\.dynamicTypeSize) private var typeSize

    /// Two columns normally; one at accessibility text sizes so labels wrap at word boundaries.
    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible()), count: typeSize.isAccessibilitySize ? 1 : 2)
    }

    var body: some View {
        LazyVGrid(columns: columns, spacing: LexSpacing.sm) {
            StatTile(icon: "flame.fill", value: "\(streak.weeks)", label: "week streak")
            StatTile(icon: "calendar", value: "\(streak.daysThisWeek)/\(streak.target)", label: "sessions this week")
            StatTile(icon: "checkmark.seal.fill", value: "\(activeConcepts)", label: "concepts")
            StatTile(icon: "exclamationmark.triangle.fill", value: "\(confidentlyWrongCount)", label: "confidently wrong")
        }
    }
}
