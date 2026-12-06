import SwiftUI

// Settings' acknowledgement card: days left (or lapsed), and Renew.
struct SettingsAcknowledgementSection: View {
    var status: AcknowledgementStatus
    var onRenew: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: LexSpacing.md) {
            Text("30-day acknowledgement").font(LexFont.heading).foregroundStyle(Color.lexText)
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    Text(status.message).font(LexFont.body).foregroundStyle(Color.lexText)
                    if status.needsWarning {
                        Button("Renew", action: onRenew).buttonStyle(.chunky(.blue, size: .small))
                    }
                }
            }
        }
    }
}
