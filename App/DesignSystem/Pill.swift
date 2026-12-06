import SwiftUI

// D1 — a filter/choice pill (screens.md "Pill / FilterPill"): unselected vs selected
// (`.on`), used for filters, confidence choices and sprint topic multi-select.

struct Pill: View {
    var text: String
    var isOn: Bool
    var icon: String?

    init(_ text: String, isOn: Bool = false, icon: String? = nil) {
        self.text = text
        self.isOn = isOn
        self.icon = icon
    }

    var body: some View {
        HStack(spacing: 5) {
            if let icon {
                Image(systemName: icon).font(.system(size: 11, weight: .heavy))
            }
            Text(text)
        }
        .font(LexFont.meta)
        .foregroundStyle(isOn ? Color.lexBlueText : Color.lexTextSecondary)
        .padding(EdgeInsets(top: 7, leading: 10, bottom: 7, trailing: 10))
        .background(isOn ? Color.lexBlueLight : Color.lexSurface)
        .overlay(
            RoundedRectangle(cornerRadius: LexRadius.sm, style: .continuous)
                .strokeBorder(isOn ? Color.lexBlue : Color.lexLine, lineWidth: LexBorder.standard)
        )
        .clipShape(RoundedRectangle(cornerRadius: LexRadius.sm, style: .continuous))
    }
}

#Preview {
    HStack(spacing: 6) {
        Pill("Sure", isOn: true)
        Pill("Think so")
        Pill("Guessing")
    }
    .padding()
}
