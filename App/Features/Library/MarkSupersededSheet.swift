import SwiftUI
import LexCore

// L1 — E1's source context menu: "Mark superseded…" picks the source that replaces this one.
struct MarkSupersededSheet: View {
    let source: Source
    let candidates: [Source]
    let onPick: (String) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List(candidates) { candidate in
                Button {
                    dismiss()
                    onPick(candidate.id)
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(candidate.title).font(LexFont.body).foregroundStyle(Color.lexText)
                        Text(candidate.shortName).font(LexFont.meta).foregroundStyle(Color.lexTextSecondary)
                    }
                }
            }
            .navigationTitle("Superseded by…")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }
}
