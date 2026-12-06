import SwiftUI

// D1 — the big tappable practice-area picker tile (screens.md "Tile"): unselected, or
// selected (`.on`, colored border/bg + trailing checkmark badge). Named `LexTile` (not the
// bare "Tile") since that word is common enough to collide with feature-local helpers.

struct LexTile: View {
    var icon: String
    var label: String
    var tint: Color
    var isOn: Bool

    var body: some View {
        HStack(spacing: 7) {
            ZStack {
                RoundedRectangle(cornerRadius: LexRadius.xs + 2, style: .continuous).fill(tint)
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Color.lexOnColor)
            }
            .frame(width: 28, height: 28)

            Text(label)
                .font(LexFont.meta)
                .foregroundStyle(Color.lexText)
                .lineLimit(2)

            Spacer(minLength: 0)
        }
        // Trailing room for the check badge, which sits inside the corner: an overhanging badge was
        // clipped on the right-hand column by the enclosing ScrollView (A2, Settings).
        .padding(EdgeInsets(top: 9, leading: 9, bottom: 9, trailing: 22))
        .background(isOn ? Color.lexBlueLight : Color.lexSurface)
        .overlay(
            RoundedRectangle(cornerRadius: LexRadius.md, style: .continuous)
                .strokeBorder(isOn ? Color.lexBlue : Color.lexLine, lineWidth: LexBorder.standard)
        )
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(isOn ? Color.lexBlue : Color.lexLine)
                .frame(height: LexBorder.chunky - LexBorder.standard)
                .clipShape(.rect(bottomLeadingRadius: LexRadius.md, bottomTrailingRadius: LexRadius.md))
        }
        .clipShape(RoundedRectangle(cornerRadius: LexRadius.md, style: .continuous))
        .overlay(alignment: .topTrailing) {
            if isOn {
                ZStack {
                    Circle().fill(Color.lexBlue)
                    Image(systemName: "checkmark").font(.system(size: 9, weight: .black)).foregroundStyle(Color.lexOnColor)
                }
                .frame(width: 18, height: 18)
                .padding(6)
                .accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isOn ? [.isSelected] : [])
    }
}

#Preview {
    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
        LexTile(icon: "scalemass", label: "Contract", tint: .lexBlue, isOn: true)
        LexTile(icon: "shield", label: "Data protection", tint: .lexGreen, isOn: false)
    }
    .padding()
}
