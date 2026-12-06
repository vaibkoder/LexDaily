import SwiftUI
import LexCore

/// B1's compact stand-in for several locked units: one grey row listing the practice areas that have
/// no source yet ("Add a source to unlock"), tapping through to the Library. A single locked area
/// keeps its own `UnitHeaderBanner` instead (see `LearnHome`).
struct LearnLockedUnitsRow: View {
    let areas: [Area]
    var onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(alignment: .center, spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: LexRadius.xs + 3, style: .continuous)
                        .strokeBorder(Color.lexLine, lineWidth: LexBorder.standard)
                    Image(systemName: "lock.fill")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(Color.lexTextTertiary)
                }
                .frame(width: 34, height: 34)
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 3) {
                    Text("Add a source to unlock")
                        .font(LexFont.eyebrow)
                        .lexEyebrowStyle()
                        .foregroundStyle(Color.lexTextTertiary)
                    Text(areas.map(\.name).joined(separator: " · "))
                        .font(LexFont.body)
                        .foregroundStyle(Color.lexTextSecondary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .black))
                    .foregroundStyle(Color.lexTextTertiary)
                    .accessibilityHidden(true)
            }
            .padding(EdgeInsets(top: 11, leading: 13, bottom: 11, trailing: 13))
            .background(Color.lexSurface2, in: RoundedRectangle(cornerRadius: LexRadius.lg, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: LexRadius.lg, style: .continuous)
                    .strokeBorder(Color.lexLine, style: StrokeStyle(lineWidth: LexBorder.standard, dash: [5, 4]))
            )
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens the Library")
    }
}
