import SwiftUI

// D1 — a settings-style navigation row (screens.md "ListRow (lrow)"): label + trailing chevron.

struct ListRow: View {
    var label: String
    var value: String?
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack {
                Text(label).font(LexFont.button.weight(.black)).textCase(nil)
                Spacer()
                if let value {
                    Text(value).font(LexFont.meta).foregroundStyle(Color.lexTextTertiary)
                }
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(Color.lexTextTertiary)
            }
            .foregroundStyle(Color.lexText)
            .padding(.vertical, 10)
            .contentShape(Rectangle())   // the whole row is tappable, not just its text
            .overlay(alignment: .bottom) {
                Rectangle().fill(Color.lexLine).frame(height: LexBorder.standard)
            }
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    VStack(spacing: 0) {
        ListRow(label: "Library", action: {})
        ListRow(label: "Settings", action: {})
        ListRow(label: "Sprint", value: "Off", action: {})
    }
    .padding()
}
