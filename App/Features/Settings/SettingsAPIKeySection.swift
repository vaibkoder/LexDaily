import SwiftUI
import LexCore

/// Result of the "Test key" action (→ `services.ai.ping()`).
enum SettingsKeyTestState: Equatable {
    case idle, testing, ok, failed(String)
}

// Settings' API key card: a secure field, Paste, Save, Remove, and "Test key". Only
// `sk-ant-…` plus the last 4 characters of a saved key is ever shown.
struct SettingsAPIKeySection: View {
    var provider: AIProvider = .anthropic
    var maskedKey: String?
    @Binding var keyInput: String
    var testState: SettingsKeyTestState
    var onPaste: () -> Void
    var onSave: () -> Void
    var onRemove: () -> Void
    var onTest: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: LexSpacing.md) {
            Text("\(provider.displayName) API key").font(LexFont.heading).foregroundStyle(Color.lexText)
            Card {
                VStack(alignment: .leading, spacing: 12) {
                    if let maskedKey {
                        HStack {
                            Text(maskedKey).font(LexFont.body).foregroundStyle(Color.lexText)
                            Spacer()
                            Button("Remove", action: onRemove).buttonStyle(.chunky(.red, size: .small))
                        }
                    } else {
                        Text("No key saved. Live AI grading and question generation need one — you enter it here, it's never in the app or the repo.")
                            .font(LexFont.meta)
                            .foregroundStyle(Color.lexTextTertiary)
                    }
                    SecureField(provider.keyPlaceholder, text: $keyInput)
                        .font(LexFont.body)
                        .padding(10)
                        .background(Color.lexSurface2)
                        .clipShape(RoundedRectangle(cornerRadius: LexRadius.sm, style: .continuous))
                    HStack(spacing: 8) {
                        Button("Paste", action: onPaste).buttonStyle(.chunky(.ghost, size: .small))
                        Button("Save", action: onSave)
                            .buttonStyle(.chunky(keyInput.isEmpty ? .disabled : .blue, size: .small))
                            .disabled(keyInput.isEmpty)
                        Button("Test key", action: onTest).buttonStyle(.chunky(.ghost, size: .small))
                    }
                    testStateLabel
                }
            }
        }
    }

    @ViewBuilder private var testStateLabel: some View {
        switch testState {
        case .idle:
            EmptyView()
        case .testing:
            Label("Testing…", systemImage: "ellipsis.circle")
                .font(LexFont.meta).foregroundStyle(Color.lexTextTertiary)
        case .ok:
            Label("OK", systemImage: "checkmark.circle.fill")
                .font(LexFont.meta).foregroundStyle(Color.lexGreenText)
        case .failed(let message):
            Label(message, systemImage: "xmark.circle.fill")
                .font(LexFont.meta).foregroundStyle(Color.lexRedText)
        }
    }
}
