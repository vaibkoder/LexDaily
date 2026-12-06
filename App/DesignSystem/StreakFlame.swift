import SwiftUI

// D1 — the streak indicator (screens.md "StreakFlame"): a small inline stat, or the large
// hero flame with an overlaid engraved-look numeral.

struct StreakFlame: View {
    enum Style { case small, large }

    var days: Int
    var style: Style = .small

    var body: some View {
        switch style {
        case .small:
            HStack(spacing: 4) {
                Image(systemName: "flame.fill").foregroundStyle(Color.lexOrange)
                Text("\(days)").font(LexFont.body).foregroundStyle(Color.lexText)
            }
        case .large:
            ZStack {
                // A hard-edged, alpha-shaped shadow (not a second icon) so it traces the
                // flame's own silhouette instead of mismatching it.
                Image(systemName: "flame.fill")
                    .font(.system(size: 96))
                    .foregroundStyle(Color.lexOrange)
                    .shadow(color: .lexOrangeDark, radius: 0, x: 0, y: LexChunkyOffset.circleLarge)
                Text("\(days)")
                    .font(LexFont.bigNumeral)
                    .foregroundStyle(Color.lexOnColor)
                    .shadow(color: .lexOrangeDark, radius: 0, x: 0, y: 2)
                    .offset(y: 8)
            }
            .padding(.bottom, LexChunkyOffset.circleLarge)
        }
    }
}

#Preview {
    VStack(spacing: 20) {
        StreakFlame(days: 12, style: .small)
        StreakFlame(days: 12, style: .large)
    }
    .padding()
}
