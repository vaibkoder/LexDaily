import SwiftUI

// D1 — the single circular add button, bottom-right of a list (screens.md "FAB").

struct FAB: View {
    var action: () -> Void
    /// VoiceOver label for the icon-only "+" (e.g. "Log a nugget").
    var accessibilityLabel: String = "Add"

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle().fill(Color.lexGreenDark).offset(y: LexChunkyOffset.circleSmall)
                Circle().fill(Color.lexGreen)
                Image(systemName: "plus")
                    .font(.system(size: 22, weight: .black))
                    .foregroundStyle(Color.lexOnColor)
            }
            .frame(width: 56, height: 56)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel)
        .padding(.bottom, LexChunkyOffset.circleSmall)
    }
}

#Preview {
    FAB(action: {}).padding()
}
