import SwiftUI

// A4 30-day acknowledgement (screens.md), inline in the onboarding flow. The checklist itself
// is shared with Settings' `AcknowledgementSheet` ("Renew").
struct OnboardingAcknowledgeView: View {
    @Binding var ack1: Bool
    @Binding var ack2: Bool
    @Binding var ack3: Bool
    var renewalDate: Date
    var onBack: () -> Void
    var onAcknowledge: () -> Void

    var body: some View {
        VStack(spacing: LexSpacing.lg) {
            TopBar(leading: .back, onLeading: onBack, progress: 0.75)
            ScrollView {
                AcknowledgementChecklist(ack1: $ack1, ack2: $ack2, ack3: $ack3,
                                         renewalDate: renewalDate, onAcknowledge: onAcknowledge)
            }
        }
        .padding(LexSpacing.gutter)
        .background(Color.lexBoard.ignoresSafeArea())
        .screenReady("A4")
    }
}
