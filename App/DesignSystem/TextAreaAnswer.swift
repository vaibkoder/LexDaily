import SwiftUI

// D1 — a free-text input (screens.md "TextAreaAnswer"), with an optional meta row: a counter or
// label only when the caller passes `metaLabel` (no default word counter), and "Dictate".
// Inputs use the calm reading face at body size so they scale with Dynamic Type.

struct TextAreaAnswer: View {
    @Binding var text: String
    var placeholder: String = "Type your answer…"
    var metaLabel: String?
    var onDictate: (() -> Void)?
    var minHeight: CGFloat = 96
    @ScaledMetric(relativeTo: .body) private var scale: CGFloat = 1

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ZStack(alignment: .topLeading) {
                if text.isEmpty {
                    Text(placeholder)
                        .lexReadingStyle()
                        .foregroundStyle(Color.lexTextTertiary)
                        .padding(EdgeInsets(top: 12, leading: 12, bottom: 12, trailing: 12))
                }
                TextEditor(text: $text)
                    .lexReadingStyle()
                    .foregroundStyle(Color.lexText)
                    .scrollContentBackground(.hidden)
                    .padding(6)
                    .frame(minHeight: minHeight * scale)
            }
            .background(Color.lexSurface2)
            .overlay(
                RoundedRectangle(cornerRadius: LexRadius.md, style: .continuous)
                    .strokeBorder(Color.lexLine, lineWidth: LexBorder.standard)
            )
            .clipShape(RoundedRectangle(cornerRadius: LexRadius.md, style: .continuous))

            if metaLabel != nil || onDictate != nil {
                HStack {
                    if let metaLabel {
                        Text(metaLabel)
                            .font(LexFont.meta)
                            .foregroundStyle(Color.lexTextSecondary)
                    }
                    Spacer()
                    if let onDictate {
                        Button(action: onDictate) {
                            Label("Dictate", systemImage: "mic.fill")
                        }
                        .font(LexFont.meta)
                        .foregroundStyle(Color.lexBlueText)
                    }
                }
            }
        }
    }
}

#Preview {
    @Previewable @State var text = ""
    return TextAreaAnswer(text: $text, onDictate: {})
        .padding()
}
