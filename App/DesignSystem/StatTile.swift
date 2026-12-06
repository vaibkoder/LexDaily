import SwiftUI

// D1 — the Me-screen 2x2 stat grid tile (screens.md "StatTile (st2)"): icon, big number,
// label.

struct StatTile: View {
    var icon: String
    var value: String
    var label: String

    var body: some View {
        HStack(spacing: 8) {
            ZStack {
                RoundedRectangle(cornerRadius: LexRadius.xs, style: .continuous).fill(Color.lexBlueLight)
                Image(systemName: icon).font(.system(size: 13, weight: .bold)).foregroundStyle(Color.lexBlueText)
            }
            .frame(width: 28, height: 28)

            VStack(alignment: .leading, spacing: 1) {
                Text(value).font(LexFont.prompt.weight(.black)).foregroundStyle(Color.lexText)
                Text(label).font(LexFont.meta).foregroundStyle(Color.lexTextTertiary)
            }
            Spacer(minLength: 0)
        }
        .padding(10)
        .background(Color.lexSurface)
        .overlay(
            RoundedRectangle(cornerRadius: LexRadius.md, style: .continuous)
                .strokeBorder(Color.lexLine, lineWidth: LexBorder.standard)
        )
        .clipShape(RoundedRectangle(cornerRadius: LexRadius.md, style: .continuous))
    }
}

#Preview {
    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
        StatTile(icon: "flame.fill", value: "23", label: "Day streak")
        StatTile(icon: "checkmark.seal.fill", value: "412", label: "Reviews")
        StatTile(icon: "book.fill", value: "18", label: "Nuggets")
        StatTile(icon: "clock.fill", value: "6h 20m", label: "Total time")
    }
    .padding()
}
