import SwiftUI
import LexCore

// A2 What you practise (screens.md). At least one area is required to continue.
struct OnboardingAreasView: View {
    @Binding var selected: Set<String>
    var onBack: () -> Void
    var onContinue: () -> Void

    var body: some View {
        VStack(spacing: LexSpacing.lg) {
            TopBar(leading: .back, onLeading: onBack, progress: 0.25)
            ScrollView {
                VStack(alignment: .leading, spacing: LexSpacing.lg) {
                    LexTalkRow(text: "What do you need to stay sharp on?")
                    AreaTileGrid(selected: $selected)
                    Card {
                        HStack {
                            Text("Jurisdiction").font(LexFont.body).foregroundStyle(Color.lexText)
                            Spacer()
                            Text("Singapore").font(LexFont.meta).foregroundStyle(Color.lexTextTertiary)
                        }
                    }
                }
            }
            Button("Continue", action: onContinue)
                .buttonStyle(.chunky(selected.isEmpty ? .disabled : .green))
                .disabled(selected.isEmpty)
        }
        .padding(LexSpacing.gutter)
        .background(Color.lexBoard.ignoresSafeArea())
        .screenReady("A2")
    }
}
