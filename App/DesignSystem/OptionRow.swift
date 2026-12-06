import SwiftUI

// D1 — an MCQ answer option (screens.md "OptionRow"): unselected/dim, or right/correct
// (highlighted green), or the learner's wrong pick (red).

struct OptionRow: View {
    enum State { case idle, dim, correct, wrong }

    var letter: String
    var text: String
    var state: State = .idle

    private var fg: Color {
        switch state {
        case .correct: return .lexGreenText
        case .wrong: return .lexRedText
        default: return .lexText
        }
    }

    private var accent: Color? {
        switch state {
        case .correct: return .lexGreen
        case .wrong: return .lexRed
        default: return nil
        }
    }

    private var tintBackground: Color? {
        switch state {
        case .correct: return .lexGreenLight
        case .wrong: return .lexRedLight
        default: return nil
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 9) {
            Text(letter)
                .font(LexFont.buttonSmall)
                .foregroundStyle(accent == nil ? Color.lexTextTertiary : fg)
                .frame(width: 24, height: 24)
                .background(tintBackground ?? Color.lexBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: LexRadius.xs - 1, style: .continuous)
                        .strokeBorder(accent ?? Color.lexLine, lineWidth: LexBorder.standard)
                )
            Text(text)
                .font(LexFont.body)
                .foregroundStyle(fg)
            Spacer(minLength: 0)
        }
        .padding(EdgeInsets(top: 10, leading: 11, bottom: 10, trailing: 11))
        .background(tintBackground ?? Color.lexSurface)
        .overlay(
            RoundedRectangle(cornerRadius: LexRadius.md, style: .continuous)
                .strokeBorder(accent ?? Color.lexLine, lineWidth: LexBorder.standard)
        )
        .clipShape(RoundedRectangle(cornerRadius: LexRadius.md, style: .continuous))
        .opacity(state == .dim ? 0.55 : 1)
        .accessibilityElement(children: .combine)
        .accessibilityValue(state == .correct ? "Correct answer" : state == .wrong ? "Your answer, incorrect" : "")
    }
}

#Preview {
    VStack(spacing: 8) {
        OptionRow(letter: "A", text: "Contractual breach", state: .idle)
        OptionRow(letter: "B", text: "Negligent misstatement", state: .correct)
        OptionRow(letter: "C", text: "Passing off", state: .dim)
        OptionRow(letter: "D", text: "Conversion", state: .wrong)
    }
    .padding()
}
