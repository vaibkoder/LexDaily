import SwiftUI

/// The optional note: a text area plus a mic for on-device dictation. Dictation text is appended to what's
/// already typed; it never leaves the iPhone and the audio isn't kept. If dictation can't run, it says so
/// in words and typing keeps working.
struct VetNoteSection: View {
    @Binding var text: String
    @State private var transcriber = OnDeviceTranscriber()
    /// The note as it was when dictation started; partial results are appended to this.
    @State private var base = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Note (optional)")
                .font(LexFont.eyebrow).lexEyebrowStyle().foregroundStyle(Color.lexTextSecondary)
            TextAreaAnswer(text: $text, placeholder: "What should change? A quick note is enough.", minHeight: 110)
            HStack(alignment: .center, spacing: 12) {
                MicButton(style: .small, isRecording: transcriber.isListening,
                          action: toggle,
                          accessibilityLabel: transcriber.isListening ? "Stop dictating" : "Dictate a note")
                VStack(alignment: .leading, spacing: 2) {
                    statusLine
                    Text("Transcribed on this iPhone. Audio isn't kept.")
                        .font(LexFont.meta).foregroundStyle(Color.lexTextTertiary)
                }
            }
            Text("Names, amounts and contact details are masked before the note is saved.")
                .font(LexFont.meta).foregroundStyle(Color.lexTextTertiary)
        }
        .onDisappear { transcriber.stop() }
        #if DEBUG
        .task {
            if LaunchArgs.screen?.state == "dictation-off" { transcriber.markUnavailableForPreview() }
        }
        #endif
    }

    @ViewBuilder private var statusLine: some View {
        switch transcriber.state {
        case .listening, .starting:
            Label("Listening. Tap the mic to stop.", systemImage: "waveform")
                .font(LexFont.meta).foregroundStyle(Color.lexBlueText)
        case .unavailable:
            Label(OnDeviceTranscriber.unavailableCopy, systemImage: "mic.slash.fill")
                .font(LexFont.meta).foregroundStyle(Color.lexGoldText)
        case .idle:
            EmptyView()
        }
    }

    private func toggle() {
        if transcriber.isListening { transcriber.stop(); return }
        base = text
        Task {
            await transcriber.start { transcript in
                let separator = base.isEmpty || base.hasSuffix(" ") || base.hasSuffix("\n") ? "" : " "
                text = base + separator + transcript
            }
        }
    }
}
