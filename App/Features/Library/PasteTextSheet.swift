import SwiftUI

// L1 — E1's "Paste text" alternative to the file importer: a plain text box, for a clause or memo
// copied from somewhere PDFKit/ZIPFoundation can't reach (e.g. an email or a chat).
struct PasteTextSheet: View {
    let onContinue: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: LexSpacing.md) {
                Text("Paste the text you want to add to your library.")
                    .font(LexFont.meta).foregroundStyle(Color.lexTextSecondary)
                TextEditor(text: $text)
                    .font(LexFont.doc)
                    .padding(8)
                    .background(Color.lexSurface)
                    .overlay(RoundedRectangle(cornerRadius: LexRadius.md, style: .continuous)
                        .strokeBorder(Color.lexLine, lineWidth: LexBorder.standard))
                    .frame(minHeight: 220)
                Button("Continue") {
                    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !trimmed.isEmpty else { return }
                    dismiss()
                    onContinue(trimmed)
                }
                .buttonStyle(.chunky(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? .disabled : .blue))
                .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(LexSpacing.gutter)
            .navigationTitle("Paste text")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }
}
