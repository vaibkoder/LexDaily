import SwiftUI
import LexCore

/// Vet one question: read it in full, give a verdict, add an optional note, save. Pushed from `VetHome`.
/// Recording a verdict changes nothing live (no retiring, no scheduling): the export is the hand-off.
struct VetQuestionView: View {
    let question: Question
    var nextNotVetted: (String) -> Question?
    var onNext: (Question) -> Void
    var onSaved: (VetRecord) -> Void
    var onCleared: (String) -> Void

    @Environment(AppServices.self) private var services
    @State private var model: VetQuestionModel
    @State private var sources: [String: Source] = [:]
    @State private var openCitation: FreeTextOpenCitation?

    init(question: Question, nextNotVetted: @escaping (String) -> Question?, onNext: @escaping (Question) -> Void,
         onSaved: @escaping (VetRecord) -> Void, onCleared: @escaping (String) -> Void) {
        self.question = question
        self.nextNotVetted = nextNotVetted
        self.onNext = onNext
        self.onSaved = onSaved
        self.onCleared = onCleared
        _model = State(initialValue: VetQuestionModel(question: question))
    }

    var body: some View {
        ScrollViewReader { proxy in
        ScrollView {
            VStack(alignment: .leading, spacing: LexSpacing.xl) {
                VetQuestionContent(question: question, sources: sources, onOpenCitation: { openCitation = FreeTextOpenCitation(citation: $0) })
                Divider()
                verdictBlock.id("verdict")
                VetNoteSection(text: $model.draft)
                actions
            }
            .padding(LexSpacing.gutter)
        }
        .task(id: model.hasRecord) { await scrollForScreenshot(proxy) }
        }
        .background(Color.lexBoard)
        .navigationTitle("Vet question")
        .navigationBarTitleDisplayMode(.inline)
        .scrollDismissesKeyboard(.interactively)
        .sheet(item: $openCitation) { item in
            FreeTextCitationDetail(citation: item.citation, source: sources[item.citation.source],
                                   onDone: { openCitation = nil })
        }
        .task {
            await model.load(repos: services.repos)
            let all = await services.repos.sources.sources()
            sources = Dictionary(all.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            ScreenReady.log(["VET"])
        }
    }

    // MARK: - Sections

    private var verdictBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Your verdict")
                .font(LexFont.eyebrow).lexEyebrowStyle().foregroundStyle(Color.lexTextSecondary)
            VetVerdictPicker(verdict: $model.verdict)
        }
    }

    private var actions: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button { save() } label: {
                Text(model.status == .saving ? "Saving…" : "Save")
            }
            .buttonStyle(.chunky(model.canSave ? .green : .disabled))
            .disabled(!model.canSave)

            statusLine

            if model.status == .saved, !model.isDirty, let next = nextNotVetted(question.id) {
                Button { onNext(next) } label: { Label("Next not vetted", systemImage: "arrow.right") }
                    .buttonStyle(.chunky(.blue))
            }
            if model.hasRecord {
                Button { clear() } label: { Label("Clear verdict", systemImage: "arrow.uturn.backward") }
                    .buttonStyle(.chunky(.ghost, size: .small))
            }
        }
    }

    @ViewBuilder private var statusLine: some View {
        switch model.status {
        case .saved where !model.isDirty:
            Label("Saved", systemImage: "checkmark.circle.fill")
                .font(LexFont.label).foregroundStyle(Color.lexGreenText)
        case .failed(let message):
            Label(message, systemImage: "exclamationmark.triangle.fill")
                .font(LexFont.meta).foregroundStyle(Color.lexRedText)
        default:
            if model.verdict == nil {
                Text("Pick a verdict to save.").font(LexFont.meta).foregroundStyle(Color.lexTextTertiary)
            }
        }
    }

    /// DEBUG `-screen VET:verdict` / `VET:dictation-off`: scroll down to the verdict block.
    private func scrollForScreenshot(_ proxy: ScrollViewProxy) async {
        #if DEBUG
        guard let state = LaunchArgs.screen?.state, state == "verdict" || state == "dictation-off" else { return }
        try? await Task.sleep(for: .milliseconds(600))
        proxy.scrollTo("verdict", anchor: .top)
        #endif
    }

    // MARK: - Actions

    private func save() {
        Task {
            if let record = await model.save(repos: services.repos, now: services.clock.now) { onSaved(record) }
        }
    }

    private func clear() {
        Task {
            if await model.clear(repos: services.repos) { onCleared(question.id) }
        }
    }
}
