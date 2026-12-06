import SwiftUI

// D1 — the tailed speech bubble paired with Lex (screens.md ".talk"/".say"): a small
// left-pointing tail rendered as a rotated square clipped behind the bubble's leading edge.

struct SpeechBubble: View {
    var text: String
    var font: Font = LexFont.body

    var body: some View {
        Text(text)
            .font(font)
            .foregroundStyle(Color.lexText)
            .padding(EdgeInsets(top: 10, leading: 14, bottom: 10, trailing: 12))
            .background(
                RoundedRectangle(cornerRadius: LexRadius.lg, style: .continuous)
                    .fill(Color.lexSurface)
                    .overlay(
                        RoundedRectangle(cornerRadius: LexRadius.lg, style: .continuous)
                            .strokeBorder(Color.lexLine, lineWidth: LexBorder.standard)
                    )
            )
            .background(alignment: .leading) {
                // The tail: a small rotated square, its top-left edge bordered to match.
                Rectangle()
                    .fill(Color.lexSurface)
                    .overlay(
                        Rectangle()
                            .strokeBorder(Color.lexLine, lineWidth: LexBorder.standard)
                    )
                    .frame(width: 12, height: 12)
                    .rotationEffect(.degrees(45))
                    .offset(x: -6)
            }
    }
}

/// A row pairing Lex with his speech bubble (screens.md "SpeechBubble + Lex"), the pattern
/// used throughout onboarding and session prompts.
struct LexTalkRow: View {
    var text: String
    var pose: LexMascot.Pose = .default
    var mascotSize: CGFloat = 52

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            LexMascot(pose: pose, size: mascotSize)
            SpeechBubble(text: text)
        }
    }
}

#Preview {
    LexTalkRow(text: "What do you need to stay sharp on?")
        .padding()
}
