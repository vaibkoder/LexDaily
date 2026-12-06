import SwiftUI

// D1 — a Learn-path unit section header (screens.md "UnitHeaderBanner"): active/colored, or
// locked (grey, lock icon, "Add a source to unlock"). Two looks:
// - `.tinted` (default): a soft tint row with a leading icon tile (also used by Quests' hero card);
// - `.solid`: the prototype's `.unit` — solid domain fill, chunky 3D shadow, eyebrow line, trailing
//   book tile and an optional currency warning chip ("SOURCE AS AT 2014 · CHECK CURRENCY").

struct UnitHeaderBanner: View {
    enum Style { case tinted, solid }

    var title: String
    var subtitle: String
    var tint: Color = .lexBlue
    var isLocked: Bool = false
    var style: Style = .tinted
    /// `.solid` only: the uppercase line above the title (e.g. "Unit 1 · 25 concepts").
    var eyebrow: String? = nil
    /// `.solid` only: the 3D shadow shade (the tint's `-d` token).
    var shadow: Color = .lexBlueDark
    /// `.solid` only: a currency warning chip under the title.
    var warning: String? = nil

    var body: some View {
        switch style {
        case .tinted: tinted
        case .solid: solid
        }
    }

    private var tinted: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: LexRadius.sm, style: .continuous)
                    .fill(isLocked ? Color.lexFaded : tint)
                Image(systemName: isLocked ? "lock.fill" : "book.closed.fill")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(isLocked ? Color.lexTextTertiary : Color.lexOnColor)
            }
            .frame(width: 40, height: 40)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(LexFont.prompt).foregroundStyle(Color.lexText)
                Text(isLocked ? "Add a source to unlock" : subtitle)
                    .font(LexFont.meta)
                    .foregroundStyle(Color.lexTextTertiary)
            }
            Spacer(minLength: 0)
        }
        .padding(EdgeInsets(top: 12, leading: 12, bottom: 12, trailing: 12))
        .background(isLocked ? Color.lexSurface2 : tint.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: LexRadius.lg, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private var solid: some View {
        let fg: Color = isLocked ? .lexTextSecondary : .lexOnColor
        return HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                if let line = eyebrow ?? (subtitle.isEmpty ? nil : subtitle) {
                    Text(line)
                        .font(LexFont.eyebrow)
                        .lexEyebrowStyle()
                        .opacity(0.85)
                }
                Text(isLocked ? "Add a source to unlock" : title)
                    .font(LexFont.unitTitle)
                if let warning, !isLocked {
                    Text(warning)
                        .font(LexFont.nodeSublabel)
                        .tracking(0.5)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 3)
                        .background(Color.lexScrim, in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                        .padding(.top, 2)
                }
            }
            .foregroundStyle(fg)
            Spacer(minLength: 0)
            ZStack {
                RoundedRectangle(cornerRadius: LexRadius.xs + 3, style: .continuous)
                    .strokeBorder(isLocked ? Color.lexLine : Color.lexOnColor.opacity(0.45), lineWidth: LexBorder.standard)
                Image(systemName: isLocked ? "lock.fill" : "book.closed.fill")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(fg)
            }
            .frame(width: 34, height: 34)
            .accessibilityHidden(true)
        }
        .padding(EdgeInsets(top: 11, leading: 13, bottom: 11, trailing: 13))
        .background(
            RoundedRectangle(cornerRadius: LexRadius.lg, style: .continuous)
                .fill(isLocked ? Color.lexSurface2 : tint)
        )
        .background(
            RoundedRectangle(cornerRadius: LexRadius.lg, style: .continuous)
                .fill(isLocked ? Color.lexLine : shadow)
                .offset(y: LexChunkyOffset.button)
        )
        .padding(.bottom, LexChunkyOffset.button)
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    VStack(spacing: 10) {
        UnitHeaderBanner(title: "Data protection", subtitle: "12 concepts · 4 fresh", tint: .lexGreen)
        UnitHeaderBanner(title: "Gambling", subtitle: "", isLocked: true)
        UnitHeaderBanner(title: "Intellectual property", subtitle: "", tint: .lexPurple, style: .solid,
                         eyebrow: "Unit 2 · 25 concepts", shadow: .lexPurpleDark,
                         warning: "SOURCE AS AT 2014 · CHECK CURRENCY")
    }
    .padding()
}
