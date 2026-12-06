import SwiftUI

// Q1 "feel" — the loading/grading placeholder: Lex in his "think" pose with a gentle bob and one line
// of copy, in place of a bare spinner. Fills the space it's given.

struct LexLoadingView: View {
    var message: String = "Thinking…"
    var mascotSize: CGFloat = 88

    @State private var bob = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: LexSpacing.md) {
            LexMascot(pose: .think, size: mascotSize)
                .offset(y: bob ? -4 : 2)
                .accessibilityHidden(true)
            Text(message)
                .font(LexFont.body)
                .foregroundStyle(Color.lexTextSecondary)
                .multilineTextAlignment(.center)
            ProgressView()
                .tint(Color.lexTextTertiary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(message)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) { bob = true }
        }
    }
}

#Preview {
    LexLoadingView(message: "Grading against your sources…")
}
