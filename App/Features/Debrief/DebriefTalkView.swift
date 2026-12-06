import SwiftUI
import LexCore

// D3 Talk it through — pushed from D2 (a matter's mic) or the `.debrief(matterId:)` route. A pushed
// root: it never wraps its own `NavigationStack` (architecture §5.6).
struct DebriefTalkView: View {
    let matter: Matter
    var autoturn: Bool = false
    var onDone: (DebriefNuggetsModel) -> Void

    @Environment(AppServices.self) private var services
    @Environment(\.dismiss) private var dismiss
    @State private var model: DebriefTalkModel
    @FocusState private var draftFocused: Bool
    @State private var showCloseConfirm = false

    init(matter: Matter, autoturn: Bool = false, onDone: @escaping (DebriefNuggetsModel) -> Void) {
        self.matter = matter
        self.autoturn = autoturn
        self.onDone = onDone
        _model = State(initialValue: DebriefTalkModel(matter: matter))
    }

    var body: some View {
        VStack(spacing: LexSpacing.md) {
            TopBar(leading: .close, onLeading: { showCloseConfirm = true }, progress: nil,
                  title: matter.codename, clockText: model.elapsedText)

            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: LexSpacing.md) {
                        ForEach(Array(model.turns.enumerated()), id: \.offset) { index, turn in
                            DebriefTurnRow(turn: turn).id(index)
                        }
                    }
                }
                .onChange(of: model.turns.count) { _, _ in
                    guard let last = model.turns.indices.last else { return }
                    withAnimation { proxy.scrollTo(last, anchor: .bottom) }
                }
            }

            if !model.pendingFollowUps.isEmpty {
                HStack(spacing: 6) {
                    ForEach(Array(model.pendingFollowUps.enumerated()), id: \.offset) { _, turn in
                        Button { draftFocused = true } label: { Pill(turn.text.value) }
                            .buttonStyle(.plain)
                    }
                }
            }

            TextAreaAnswer(text: $model.draft, placeholder: "Type what you'd say…")
                .focused($draftFocused)

            HStack(spacing: 24) {
                Spacer()
                MicButton(style: .large, isRecording: model.isRecording, action: toggleMic)
                    .accessibilityLabel(model.isRecording ? "Pause dictation" : "Start dictation")
                Spacer()
            }
            .overlay(alignment: .trailing) {
                if hasDraft {
                    Button(action: send) {
                        Image(systemName: "arrow.up.circle.fill")
                            .font(.system(size: 40, weight: .bold))
                            .foregroundStyle(Color.lexBlue)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Send")
                }
            }
            HStack(spacing: 4) {
                Text(model.isRecording ? "Tap when you're done ·" : "Tap to talk ·")
                    .font(LexFont.meta).foregroundStyle(Color.lexTextTertiary)
                Button("Type instead") { draftFocused = true }
                    .font(LexFont.meta).foregroundStyle(Color.lexBlueText)
            }

            if let error = model.errorMessage {
                WarnBox(text: error)
            }

            Button("Done, find the nuggets") { finish() }
                .buttonStyle(.chunky(canFinish ? .blue : .disabled))
                .disabled(!canFinish)
        }
        .padding(LexSpacing.gutter)
        .background(Color.lexBoard)
        .toolbar(.hidden, for: .navigationBar)
        .confirmationDialog("Leave this debrief?", isPresented: $showCloseConfirm, titleVisibility: .visible) {
            Button("Leave without saving", role: .destructive) { dismiss() }
            Button("Keep talking", role: .cancel) {}
        }
        .sheet(isPresented: Binding(get: { model.showAckSheet }, set: { model.showAckSheet = $0 })) {
            AcknowledgementSheet(onDone: { model.showAckSheet = false })
        }
        .task { await setUp() }
    }

    private var hasDraft: Bool { !model.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    /// Typed-but-unsent text counts: `finish()` sends it first, so a typist is never stuck.
    private var canFinish: Bool { model.hasUserTurn || hasDraft }

    private func send() {
        model.isRecording = false
        draftFocused = false
        Task { await model.submit(model.draft, services: services) }
    }

    private func toggleMic() {
        if model.isRecording {
            model.isRecording = false
            Task { await model.submit(model.draft, services: services) }
        } else {
            model.isRecording = true
            draftFocused = true
        }
    }

    private func setUp() async {
        model.start(services: services)
        if autoturn {
            await model.submit("Acme Holdings pushed back on the cap again; we landed at 12 months' fees.",
                               services: services)
        }
        ScreenReady.log(["D3"])
    }

    private func finish() {
        Task {
            if hasDraft {
                model.isRecording = false
                await model.submit(model.draft, services: services)
            }
            onDone(DebriefNuggetsModel(matter: matter, debriefId: model.debriefId, turns: model.turns))
        }
    }
}

private struct DebriefTurnRow: View {
    let turn: DebriefTurn

    var body: some View {
        if turn.role == .lex {
            LexTalkRow(text: turn.text.value, pose: .think, mascotSize: 36)
        } else {
            HStack {
                Spacer(minLength: 40)
                Text(turn.text.value)
                    .font(LexFont.body).foregroundStyle(Color.lexText)
                    .padding(10)
                    .background(Color.lexBlueLight)
                    .clipShape(RoundedRectangle(cornerRadius: LexRadius.md, style: .continuous))
            }
        }
    }
}
