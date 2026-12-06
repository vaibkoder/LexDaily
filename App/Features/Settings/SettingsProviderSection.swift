import SwiftUI
import LexCore

// ADR-0003: the AI provider picker. Anthropic is the default; DeepSeek is opt-in, and choosing it asks
// for a fresh acknowledgement that names DeepSeek's terms.
struct SettingsProviderSection: View {
    var provider: AIProvider
    var onSelect: (AIProvider) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: LexSpacing.md) {
            Text("AI provider").font(LexFont.heading).foregroundStyle(Color.lexText)
            VStack(spacing: 8) {
                ForEach(AIProvider.allCases, id: \.self) { p in
                    Button { onSelect(p) } label: {
                        GoalOption(title: p.displayName, subtitle: p.pickerSubtitle, isOn: provider == p)
                    }
                    .buttonStyle(.plain)
                }
            }
            if provider == .deepseek {
                WarnBox(text: AIProvider.deepseek.termsLine)
            }
        }
    }
}

/// Provider copy used by the picker, the acknowledgement and the privacy card (facts: ADR-0003).
extension AIProvider {
    var pickerSubtitle: String {
        switch self {
        case .anthropic: "Default · US"
        case .deepseek: "Opt-in · China"
        }
    }

    /// The first acknowledgement line's parenthetical, and the DeepSeek warning.
    var termsLine: String {
        switch self {
        case .anthropic:
            "Anthropic API: no training on inputs, kept up to 30 days, stored in the US."
        case .deepseek:
            "DeepSeek API: stored in China, may be used to train its models unless you opt out "
                + "(privacy@deepseek.com), kept as long as DeepSeek needs it."
        }
    }

    var keyPlaceholder: String {
        switch self {
        case .anthropic: "sk-ant-…"
        case .deepseek: "sk-…"
        }
    }
}
