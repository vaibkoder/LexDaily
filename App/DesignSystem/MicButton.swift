import SwiftUI

// D1 — the debrief record button (screens.md "MicButton"): small/static for list rows, or
// large/pulsing while actively recording.

struct MicButton: View {
    enum Style { case small, large }

    var style: Style = .small
    var isRecording: Bool = false
    var action: () -> Void
    /// VoiceOver label for the icon-only mic; nil = "Record a debrief" / "Stop recording".
    var accessibilityLabel: String? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var diameter: CGFloat { style == .small ? 40 : 74 }

    var body: some View {
        Button(action: action) {
            ZStack {
                if style == .large && isRecording {
                    Circle()
                        .strokeBorder(Color.lexBlue, lineWidth: 4)
                        .opacity(0.25)
                        .frame(width: diameter + 20, height: diameter + 20)
                        .scaleEffect(isRecording ? 1.15 : 1)
                        .animation(reduceMotion ? nil : .easeOut(duration: 1.8).repeatForever(autoreverses: false),
                                   value: isRecording)
                }
                Circle()
                    .fill(Color.lexBlueDark)
                    .frame(width: diameter, height: diameter)
                    .offset(y: style == .small ? LexChunkyOffset.circleSmall : LexChunkyOffset.circleLarge)
                Circle()
                    .fill(Color.lexBlue)
                    .frame(width: diameter, height: diameter)
                Image(systemName: "mic.fill")
                    .font(.system(size: diameter * 0.36, weight: .bold))
                    .foregroundStyle(Color.lexOnColor)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel ?? (isRecording ? "Stop recording" : "Record a debrief"))
        .padding(.bottom, style == .small ? LexChunkyOffset.circleSmall : LexChunkyOffset.circleLarge)
    }
}

#Preview {
    HStack(spacing: 24) {
        MicButton(style: .small, action: {})
        MicButton(style: .large, isRecording: true, action: {})
    }
    .padding()
}
