import SwiftUI

// D1 — an acknowledgement checkbox row (screens.md "CheckboxRow (Acknowledgement)"):
// checked / unchecked box with a label, used on A4 and the 30-day acknowledgement sheet.

struct CheckboxRow: View {
    var text: String
    @Binding var isChecked: Bool

    var body: some View {
        Button {
            withAnimation(.easeOut(duration: 0.1)) { isChecked.toggle() }
        } label: {
            HStack(alignment: .top, spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: LexRadius.xs - 1, style: .continuous)
                        .fill(isChecked ? Color.lexBlue : Color.lexSurface)
                        .overlay(
                            RoundedRectangle(cornerRadius: LexRadius.xs - 1, style: .continuous)
                                .strokeBorder(isChecked ? Color.lexBlueDark : Color.lexLine, lineWidth: LexBorder.standard)
                        )
                    if isChecked {
                        Image(systemName: "checkmark")
                            .font(.system(size: 12, weight: .black))
                            .foregroundStyle(Color.lexOnColor)
                    }
                }
                .frame(width: 24, height: 24)

                Text(text)
                    .font(LexFont.body)
                    .foregroundStyle(Color.lexText)
                    .multilineTextAlignment(.leading)
            }
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    @Previewable @State var checked = false
    return CheckboxRow(text: "I understand this app is not a source of law.", isChecked: $checked)
        .padding()
}
