import SwiftUI

// D1 — the weekly-target picker row (screens.md "GoalOption"): unselected vs selected (`.on`).

struct GoalOption: View {
    var title: String
    var subtitle: String
    var isOn: Bool

    var body: some View {
        // Large text: title and subtitle stack instead of hyphenating the title.
        ViewThatFits(in: .horizontal) {
            HStack {
                Text(title).font(LexFont.button.weight(.black)).textCase(nil).fixedSize()
                Spacer()
                Text(subtitle).font(LexFont.meta).fixedSize()
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(LexFont.button.weight(.black)).textCase(nil)
                Text(subtitle).font(LexFont.meta)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .foregroundStyle(isOn ? Color.lexBlueText : Color.lexText)
        .padding(EdgeInsets(top: 12, leading: 13, bottom: 12, trailing: 13))
        .background(isOn ? Color.lexBlueLight : Color.lexSurface)
        .overlay(
            RoundedRectangle(cornerRadius: LexRadius.md, style: .continuous)
                .strokeBorder(isOn ? Color.lexBlue : Color.lexLine, lineWidth: LexBorder.standard)
        )
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(isOn ? Color.lexBlue : Color.lexLine)
                .frame(height: LexBorder.chunky - LexBorder.standard)
                .clipShape(.rect(bottomLeadingRadius: LexRadius.md, bottomTrailingRadius: LexRadius.md))
        }
        .clipShape(RoundedRectangle(cornerRadius: LexRadius.md, style: .continuous))
    }
}

#Preview {
    VStack(spacing: 8) {
        GoalOption(title: "3 a week", subtitle: "Steady", isOn: false)
        GoalOption(title: "5 a week", subtitle: "Serious", isOn: true)
        GoalOption(title: "7 a week", subtitle: "Intense", isOn: false)
    }
    .padding()
}
