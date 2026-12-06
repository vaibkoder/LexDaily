import SwiftUI

// D1 — a colored semantic status tag (screens.md "Badge (bdg)"): currency (green
// "Current" / gold "Check currency" / red "Stale"), category (Hypothetical=blue,
// Recall=green), or a generic domain-colored tag. The caller picks the tint; this view
// stays dumb.

struct Badge: View {
    var text: String
    var tint: Color
    var tintLight: Color
    var icon: String?

    init(_ text: String, tint: Color, tintLight: Color, icon: String? = nil) {
        self.text = text
        self.tint = tint
        self.tintLight = tintLight
        self.icon = icon
    }

    /// Convenience for the three currency states (design-tokens.md / screens.md E1/E3).
    static func currency(_ status: Status) -> Badge {
        switch status {
        case .current: return Badge("Current", tint: .lexGreenText, tintLight: .lexGreenLight)
        case .check: return Badge("Check currency", tint: .lexGoldText, tintLight: .lexGoldLight, icon: "exclamationmark.triangle.fill")
        case .stale: return Badge("Stale", tint: .lexRedText, tintLight: .lexRedLight)
        }
    }

    enum Status { case current, check, stale }

    var body: some View {
        HStack(spacing: 4) {
            if let icon {
                Image(systemName: icon).font(.system(size: 9, weight: .black))
            }
            Text(text)
        }
        .font(LexFont.eyebrow)
        .lexEyebrowStyle()
        .foregroundStyle(tint)
        .padding(EdgeInsets(top: 5, leading: 7, bottom: 5, trailing: 7))
        .background(tintLight, in: RoundedRectangle(cornerRadius: LexRadius.xs - 1, style: .continuous))
        .fixedSize()   // a one- or two-word tag: never hyphenated mid-word at large text sizes
    }
}

#Preview {
    HStack(spacing: 8) {
        Badge.currency(.current)
        Badge.currency(.check)
        Badge.currency(.stale)
        Badge("Hypothetical", tint: .lexBlueText, tintLight: .lexBlueLight)
    }
    .padding()
}
