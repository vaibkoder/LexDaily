import SwiftUI

// D1 — the screen top bar (screens.md "TopBar (ltop)"): a close/✕ variant with a progress
// bar and clock (session flow), a back/‹ variant with just a progress bar (onboarding), or a
// back/‹ variant with a plain title and no bar (settings-style subscreens).

struct TopBar: View {
    enum Leading { case close, back }

    var leading: Leading
    var onLeading: () -> Void
    /// nil hides the progress bar entirely (the plain-title settings variant).
    var progress: Double?
    var progressTint: Color = .lexBlue
    var title: String?
    var clockText: String?

    var body: some View {
        HStack(spacing: 10) {
            Button(action: onLeading) {
                Image(systemName: leading == .close ? "xmark" : "chevron.left")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Color.lexText)
                    .frame(minWidth: 28, minHeight: 32)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(leading == .close ? "Close" : "Back")

            if let progress {
                ProgressBar(progress: progress, tint: progressTint)
            } else if let title {
                Text(title).font(LexFont.barTitle).foregroundStyle(Color.lexText)
            }

            Spacer(minLength: 0)

            if let clockText {
                Label(clockText, systemImage: "clock")
                    .font(LexFont.meta)
                    .foregroundStyle(Color.lexTextSecondary)
            }
        }
        .padding(.vertical, 8)
    }
}

#Preview {
    VStack(spacing: 16) {
        TopBar(leading: .close, onLeading: {}, progress: 0.4, clockText: "4:12")
        TopBar(leading: .back, onLeading: {}, progress: 0.5)
        TopBar(leading: .back, onLeading: {}, progress: nil, title: "Settings")
    }
    .padding()
}
