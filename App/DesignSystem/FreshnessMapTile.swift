import SwiftUI

// D1 — a per-topic freshness tile (screens.md "FreshnessMapTile"), colored by percentage
// fresh with a label and the percentage. Thresholds match the path's node states
// (`ProgressMath.pathNodes`): ≥90 fresh (green), 70–89 fading (gold/amber), <70 rusty (red).

struct FreshnessMapTile: View {
    var label: String
    /// 0...100
    var percent: Int

    private var tint: Color {
        switch percent {
        case 90...: return .lexGreen
        case 70..<90: return .lexGold
        default: return .lexRed
        }
    }

    var body: some View {
        VStack(spacing: 4) {
            Text("\(percent)%")
                .font(LexFont.buttonSmall)
                .foregroundStyle(Color.lexOnColor)
            Text(label)
                .font(.system(size: 9, weight: .heavy, design: .rounded))
                .foregroundStyle(Color.lexOnColor.opacity(0.9))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(8)
        .frame(maxWidth: .infinity)
        .background(tint)
        .clipShape(RoundedRectangle(cornerRadius: LexRadius.xs + 2, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    HStack(spacing: 8) {
        FreshnessMapTile(label: "PDPA", percent: 94)
        FreshnessMapTile(label: "IP", percent: 78)
        FreshnessMapTile(label: "Torts", percent: 18)
    }
    .padding()
}
