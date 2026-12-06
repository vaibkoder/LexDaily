import SwiftUI

// D1 — the 3-up session-complete stat tile (screens.md "ScoreTile"): Freshness / Key
// points / Time.

struct ScoreTile: View {
    var value: String
    var label: String
    var tint: Color = .lexBlue

    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(LexFont.scoreNumber)
                .foregroundStyle(tint)
            Text(label)
                .font(LexFont.meta)
                .foregroundStyle(Color.lexTextTertiary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(Color.lexSurface)
        .overlay(
            RoundedRectangle(cornerRadius: LexRadius.lg, style: .continuous)
                .strokeBorder(Color.lexLine, lineWidth: LexBorder.standard)
        )
        .clipShape(RoundedRectangle(cornerRadius: LexRadius.lg, style: .continuous))
    }
}

#Preview {
    HStack(spacing: 8) {
        ScoreTile(value: "92%", label: "Freshness", tint: .lexGreen)
        ScoreTile(value: "4/5", label: "Key points", tint: .lexBlue)
        ScoreTile(value: "12m", label: "Time", tint: .lexOrange)
    }
    .padding()
}
