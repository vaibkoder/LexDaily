import SwiftUI

/// F2's 12-week activity strip (`ProgressMath.rhythm`) — private, and never shareable (invariant 4:
/// no export or share button, ever).
struct MeRhythmSection: View {
    /// `[week][day]`, 0/1/2+ completed sessions.
    var rhythm: [[Int]]

    var body: some View {
        VStack(alignment: .leading, spacing: LexSpacing.sm) {
            Text("Rhythm · 12 weeks").font(LexFont.heading).foregroundStyle(Color.lexText)
            Card { RhythmStrip(weeks: rhythm.map { $0.map(level) }) }
        }
    }

    private func level(_ count: Int) -> RhythmStrip.Level {
        switch count {
        case 0: return .empty
        case 1: return .level1
        default: return .level2
        }
    }
}
