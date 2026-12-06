import SwiftUI

// D1 — the base card container (screens.md "Card"): plain 2px border, or the `.b4` chunky
// bottom-border variant. The single canonical container every feature composes with.

struct Card<Content: View>: View {
    var chunky: Bool = false
    var radius: CGFloat = LexRadius.lg
    var padding: CGFloat = 12
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.lexSurface)
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(Color.lexLine, lineWidth: LexBorder.standard)
            )
            .overlay(alignment: .bottom) {
                if chunky {
                    Rectangle()
                        .fill(Color.lexLine)
                        .frame(height: LexBorder.chunky - LexBorder.standard)
                        .clipShape(
                            .rect(bottomLeadingRadius: radius, bottomTrailingRadius: radius)
                        )
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
    }
}

#Preview {
    VStack(spacing: 12) {
        Card { Text("Plain card").font(LexFont.body) }
        Card(chunky: true) { Text("Chunky card").font(LexFont.body) }
    }
    .padding()
}
