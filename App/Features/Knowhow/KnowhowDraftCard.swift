import SwiftUI

/// C1's "you kept a draft" row. The draft is in memory only (invariant 3), so it says so.
struct KnowhowDraftCard: View {
    let onContinue: () -> Void

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: LexSpacing.sm) {
                Label("Unsaved draft", systemImage: "square.and.pencil")
                    .font(LexFont.label)
                    .foregroundStyle(Color.lexText)
                Text("Kept on this device until the app is closed. It isn\u{2019}t saved yet.")
                    .font(LexFont.metaReading)
                    .foregroundStyle(Color.lexTextSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Continue draft", action: onContinue)
                    .buttonStyle(.chunky(.ghost, size: .small))
            }
        }
    }
}
