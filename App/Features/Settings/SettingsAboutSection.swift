import SwiftUI
import LexCore

// Settings' about/privacy card: what goes to the chosen AI provider, where the data lives, that there are
// no accounts, and that aliases never leave the phone (invariants 3–5).
struct SettingsAboutSection: View {
    var provider: AIProvider = .anthropic

    var body: some View {
        VStack(alignment: .leading, spacing: LexSpacing.md) {
            Text("About & privacy").font(LexFont.heading).foregroundStyle(Color.lexText)
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    row("Only redacted text and citations from your own library are sent to \(provider.displayName), to grade answers and generate questions. \(provider.termsLine)")
                    row("Everything else — your library, history and progress — lives only in this app's storage on this device.")
                    row("There are no accounts and nothing is synced, unless you turn on iCloud Backup above.")
                    row("Real names in your alias list never leave this phone, and never reach the AI.")
                    row("LexDaily is never itself a source of law — every question cites your own material.")
                }
            }
        }
    }

    private func row(_ text: String) -> some View {
        Text(text).font(LexFont.meta).foregroundStyle(Color.lexTextSecondary)
    }
}
