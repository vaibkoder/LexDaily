import SwiftUI

// D1 — the sticky bottom feedback sheet shown after grading an answer (screens.md B3/B5).
// Bleeds to the screen edges then re-pads (design-tokens.md "Spacing rhythm"). The
// prototype has no full-incorrect/red variant in its screens, but the card asks for one.

struct FeedbackSheet: View {
    enum Tone {
        case green, orange, red

        var background: Color {
            switch self {
            case .green: return .lexGreenLight
            case .orange: return .lexOrangeLight
            case .red: return .lexRedLight
            }
        }

        var accent: Color {
            switch self {
            case .green: return .lexGreen
            case .orange: return .lexOrange
            case .red: return .lexRed
            }
        }

        var text: Color {
            switch self {
            case .green: return .lexGreenText
            case .orange: return .lexOrangeText
            case .red: return .lexRedText
            }
        }

        var icon: String {
            switch self {
            case .green: return "checkmark"
            case .orange: return "circle.lefthalf.filled"
            case .red: return "xmark"
            }
        }
    }

    var tone: Tone
    var title: String
    var message: String
    var actionTitle: String = "Continue"
    /// Green sheets show Lex cheering ("wow"), per Q1's pose changes.
    var showsMascot: Bool = true
    var action: () -> Void

    /// Flips on appear so the success/warning haptic fires once per sheet.
    @State private var shown = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                ZStack {
                    Circle().fill(tone.accent)
                    Image(systemName: tone.icon)
                        .font(.system(size: 13, weight: .black))
                        .foregroundStyle(Color.lexOnColor)
                }
                .frame(width: 30, height: 30)
                .accessibilityHidden(true)
                Text(title)
                    .font(LexFont.sheetHeading)
                    .foregroundStyle(tone.text)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                if showsMascot, tone == .green {
                    LexMascot(pose: .wow, size: 48)
                        .padding(.top, -18)
                        .padding(.bottom, -8)
                }
            }
            Text(message)
                .font(LexFont.sheetBody)
                .foregroundStyle(tone.text)
            Button(actionTitle, action: action)
                .buttonStyle(.chunky(tone == .red ? .red : tone == .orange ? .orange : .green))
        }
        .padding(EdgeInsets(top: 14, leading: 16, bottom: 18, trailing: 16))
        .frame(maxWidth: .infinity)
        .background(tone.background)
        .sensoryFeedback(.success, trigger: shown) { _, now in now && tone == .green }
        .sensoryFeedback(.warning, trigger: shown) { _, now in now && tone == .red }
        .onAppear { shown = true }
    }
}

#Preview {
    FeedbackSheet(tone: .green, title: "Correct!", message: "Every key point matched your source.", action: {})
}
