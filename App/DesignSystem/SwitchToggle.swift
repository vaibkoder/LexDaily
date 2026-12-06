import SwiftUI

// D1 — a custom on/off switch (screens.md "SwitchToggle") matching the chunky look, since
// the system `Toggle` doesn't carry the app's border/track styling.

struct SwitchToggle: View {
    @Binding var isOn: Bool

    var body: some View {
        Button {
            withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) { isOn.toggle() }
        } label: {
            Capsule()
                .fill(isOn ? Color.lexGreen : Color.lexLine)
                .frame(width: 40, height: 24)
                .overlay(alignment: isOn ? .trailing : .leading) {
                    Circle()
                        .fill(Color.lexBackground)
                        .frame(width: 18, height: 18)
                        .shadow(color: .black.opacity(0.15), radius: 0, x: 0, y: 2)
                        .padding(3)
                }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(.isButton)
        .accessibilityValue(isOn ? "On" : "Off")
    }
}

#Preview {
    @Previewable @State var on = true
    return SwitchToggle(isOn: $on).padding()
}
