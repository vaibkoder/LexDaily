import SwiftUI
import LexCore

// S1: A4's content, shared between the inline onboarding step and this sheet
// (shown when `AIGate` throws `.acknowledgementLapsed`, or from Settings' "Renew").

/// The A4 checklist content (screens.md copy exactly), reused by onboarding and the sheet.
struct AcknowledgementChecklist: View {
    @Binding var ack1: Bool
    @Binding var ack2: Bool
    @Binding var ack3: Bool
    var renewalDate: Date
    /// ADR-0003: the acknowledgement names the provider it covers.
    var provider: AIProvider = .anthropic
    var onAcknowledge: () -> Void

    private var allChecked: Bool { ack1 && ack2 && ack3 }

    var body: some View {
        VStack(alignment: .leading, spacing: LexSpacing.lg) {
            LexTalkRow(text: "Quick one before you add material.", pose: .think)
            Card(chunky: true) {
                VStack(alignment: .leading, spacing: 16) {
                    CheckboxRow(text: "I'm permitted to have this material processed by an AI provider "
                        + "(\(provider.termsLine.dropLast()))",
                        isChecked: $ack1)
                    CheckboxRow(text: "My uploads are for my own study and comply with copyright, for "
                        + "example a reasonable portion for study under the Copyright Act 2021, s 194.",
                        isChecked: $ack2)
                    CheckboxRow(text: "I anonymise client details in anything I log, upload or say.",
                               isChecked: $ack3)
                }
            }
            Text("Asked again on \(Self.formatted(renewalDate))")
                .font(LexFont.meta)
                .foregroundStyle(Color.lexTextTertiary)
                .frame(maxWidth: .infinity, alignment: .center)
            Button("I acknowledge", action: onAcknowledge)
                .buttonStyle(.chunky(allChecked ? .blue : .disabled))
                .disabled(!allChecked)
        }
    }

    private static func formatted(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "d MMM yyyy"
        return f.string(from: date)
    }
}

struct AcknowledgementSheet: View {
    let onDone: () -> Void
    @Environment(AppServices.self) private var services
    @State private var ack1 = false
    @State private var ack2 = false
    @State private var ack3 = false
    @State private var provider: AIProvider = .anthropic

    var body: some View {
        ScrollView {
            AcknowledgementChecklist(ack1: $ack1, ack2: $ack2, ack3: $ack3,
                                     renewalDate: services.clock.now.addingTimeInterval(30 * 86_400),
                                     provider: provider,
                                     onAcknowledge: acknowledge)
                .padding(LexSpacing.gutter)
        }
        .background(Color.lexBoard.ignoresSafeArea())
        .task { provider = await services.repos.settings.settings().provider }
    }

    private func acknowledge() {
        Task {
            await services.repos.settings.acknowledge(at: services.clock.now)
            onDone()
        }
    }
}
