import SwiftUI

// D1 — Lex the smooth-coated otter. Shipped as a fixed-palette vector asset (3 pose image
// sets exported by `scripts/export_mascot.mjs`) rather than theme-token colours, since the
// otter palette intentionally doesn't reflow with dark mode (design-tokens.md).

struct LexMascot: View {
    enum Pose: String {
        case `default` = "LexDefault"
        case wow = "LexWow"
        case think = "LexThink"
    }

    var pose: Pose = .default
    var size: CGFloat = 96
    /// Decorative by default (hidden from VoiceOver). Pass a label only where the otter itself carries
    /// meaning that the surrounding text doesn't.
    var label: String? = nil

    /// The generator's viewBox is 120x130 — keep that aspect ratio at any requested width.
    private var height: CGFloat { size * 130 / 120 }

    var body: some View {
        Image(pose.rawValue)
            .resizable()
            .renderingMode(.original)
            .aspectRatio(contentMode: .fit)
            .frame(width: size, height: height)
            .accessibilityElement()
            .accessibilityLabel(label ?? "")
            .accessibilityAddTraits(.isImage)
            .accessibilityHidden(label == nil)
    }
}

#Preview {
    HStack(spacing: 16) {
        LexMascot(pose: .default, size: 80)
        LexMascot(pose: .wow, size: 80)
        LexMascot(pose: .think, size: 80)
    }
    .padding()
}
