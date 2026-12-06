import SwiftUI
import LexCore

// Verdicts are always shown as words + an icon, never colour alone.

extension VetVerdict {
    var vetIcon: String {
        switch self {
        case .approve: "checkmark.circle.fill"
        case .tweak: "pencil.circle.fill"
        case .reject: "xmark.circle.fill"
        }
    }

    var vetTint: Color {
        switch self {
        case .approve: .lexGreenText
        case .tweak: .lexGoldText
        case .reject: .lexRedText
        }
    }

    var vetTintLight: Color {
        switch self {
        case .approve: .lexGreenLight
        case .tweak: .lexGoldLight
        case .reject: .lexRedLight
        }
    }

    var vetAccent: Color {
        switch self {
        case .approve: .lexGreen
        case .tweak: .lexGold
        case .reject: .lexRed
        }
    }
}

/// "Approve" / "Needs tweak" / "Reject" as a tag, or "Not vetted" when there is no verdict.
struct VetVerdictBadge: View {
    var verdict: VetVerdict?

    var body: some View {
        if let verdict {
            Badge(verdict.label, tint: verdict.vetTint, tintLight: verdict.vetTintLight, icon: verdict.vetIcon)
        } else {
            Badge("Not vetted", tint: .lexTextSecondary, tintLight: .lexSurface2, icon: "circle.dashed")
        }
    }
}
