import SwiftUI
import LexCore

// L2b — E4 Concept triage (screens.md; architecture §5.6, §8, §14): review the concepts Lex
// proposed from one source before anything is scheduled. Pushed root: never creates its own
// NavigationStack (L1's Library pushes it after a save; `ScreenHost` hosts it full-screen for
// `-screen E4…`, with the first non-seed source).
struct TriageView: View {
    let sourceId: String

    @Environment(AppServices.self) private var services
    @Environment(\.dismiss) private var dismiss
    @State private var model = TriageModel()
    @State private var showAckSheet = false
    @State private var started = false

    var body: some View {
        Group {
            switch model.phase {
            case .loading:
                loadingView(text: "Lex is reading…")
            case .needsAcknowledgement:
                needsAckView
            case .empty:
                emptyView
            case .triage:
                triageView
            case .readyToGenerate:
                readyToGenerateView
            case .generating:
                loadingView(text: "Lex is drafting questions…")
            case .summary(let passed, let dropped):
                summaryView(passed: passed, dropped: dropped)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.lexBoard)
        .sheet(isPresented: editSheetPresented) {
            ConceptEditSheet(model: model, onSave: handleSaveEdit)
        }
        .sheet(isPresented: $showAckSheet, onDismiss: { Task { await ackSheetDismissed() } }) {
            AcknowledgementSheet(onDone: { showAckSheet = false })
        }
        .task {
            guard !started else { return }
            started = true
            await startIfAcknowledged()
        }
    }

    private var editSheetPresented: Binding<Bool> {
        Binding(get: { model.editing != nil }, set: { if !$0 { model.cancelEdit() } })
    }

    // MARK: - Phases

    private func loadingView(text: String) -> some View {
        VStack(spacing: LexSpacing.lg) {
            Spacer()
            LexMascot(pose: .think, size: 88)
            ProgressView()
            Text(text).font(LexFont.body).foregroundStyle(Color.lexTextSecondary)
            Spacer()
        }
        .padding(LexSpacing.gutter)
    }

    /// The acknowledgement sheet was swiped away without acknowledging: nothing is read, and the
    /// user can retry rather than being left on "Lex is reading…".
    private var needsAckView: some View {
        VStack(spacing: LexSpacing.lg) {
            Spacer()
            LexTalkRow(text: "I can't read this source until you renew the 30-day acknowledgement.", pose: .think)
            Button("Review acknowledgement") { showAckSheet = true }.buttonStyle(.chunky(.blue))
            Button("Not now") { dismiss() }.buttonStyle(.chunky(.ghost))
            Spacer()
        }
        .padding(LexSpacing.gutter)
    }

    private var emptyView: some View {
        VStack(spacing: LexSpacing.lg) {
            Spacer()
            LexTalkRow(text: "Nothing to review here — Lex didn't find a new concept in this source.",
                      pose: .think)
            Button("Done") { dismiss() }.buttonStyle(.chunky(.blue))
            Spacer()
        }
        .padding(LexSpacing.gutter)
    }

    private var triageView: some View {
        VStack(alignment: .leading, spacing: LexSpacing.lg) {
            VStack(spacing: 4) {
                TopBar(leading: .close, onLeading: { dismiss() }, progress: model.progress)
                HStack {
                    Spacer()
                    Text("\(model.currentPosition)/\(model.totalCount)")
                        .font(LexFont.meta).foregroundStyle(Color.lexTextTertiary)
                }
            }

            Text("Keep this concept?").font(LexFont.heading).foregroundStyle(Color.lexText)

            Spacer(minLength: LexSpacing.md)

            if model.currentProposal != nil {
                SwipeCardStack(items: cardItems, content: { card in
                    ConceptTriageCard(proposal: card.proposal, passage: model.passage(id: card.proposal.anchorPassageId),
                                      source: model.source)
                }, onSwipe: { _, keep in keep ? handleKeep() : handleDrop() })
                .frame(maxWidth: .infinity)
            }

            Spacer(minLength: LexSpacing.md)

            HStack(spacing: LexSpacing.md) {
                Button("Drop", action: handleDrop).buttonStyle(.chunky(.red))
                Button("Edit", action: handleEdit).buttonStyle(.chunky(.ghost))
                Button("Keep", action: handleKeep).buttonStyle(.chunky(.green))
            }

            Text("Nothing is scheduled until you keep it")
                .font(LexFont.meta).foregroundStyle(Color.lexTextTertiary)
                .frame(maxWidth: .infinity, alignment: .center)
        }
        .padding(LexSpacing.gutter)
    }

    private var readyToGenerateView: some View {
        VStack(spacing: LexSpacing.lg) {
            Spacer()
            LexTalkRow(text: "That's every proposal — ready to turn what you kept into questions?",
                      pose: .default)
            Card {
                VStack(alignment: .leading, spacing: 6) {
                    Text("\(model.keptConcepts.count) kept").font(LexFont.body).foregroundStyle(Color.lexText)
                    Text("\(model.droppedCount) dropped").font(LexFont.meta).foregroundStyle(Color.lexTextSecondary)
                }
            }
            Button("Make questions") { Task { await generate() } }
                .buttonStyle(.chunky(.blue))
            Spacer()
        }
        .padding(LexSpacing.gutter)
    }

    private func summaryView(passed: Int, dropped: Int) -> some View {
        VStack(spacing: LexSpacing.lg) {
            Spacer()
            LexMascot(pose: .wow, size: 96)
            Text("\(passed) question\(passed == 1 ? "" : "s") passed the checks · \(dropped) dropped")
                .font(LexFont.heading)
                .multilineTextAlignment(.center)
                .foregroundStyle(Color.lexText)
            Button("Done") { dismiss() }.buttonStyle(.chunky(.blue))
            Spacer()
        }
        .padding(LexSpacing.gutter)
    }

    // MARK: - Swipe items (SwipeCardStack needs Identifiable; ConceptProposal isn't)

    private struct TriageCard: Identifiable {
        let id: String
        let proposal: ConceptProposal
    }

    private var cardItems: [TriageCard] {
        model.queue.map { TriageCard(id: $0.concept.id, proposal: $0) }
    }

    // MARK: - Actions

    private func handleKeep() {
        guard let concept = model.keepTop() else { return }
        persist(concept)
    }

    private func handleDrop() {
        guard let concept = model.dropTop() else { return }
        persist(concept)
    }

    private func handleEdit() {
        model.startEdit()
        ScreenReady.log(["E4"])
    }

    private func handleSaveEdit() {
        guard let concept = model.saveEdit() else { return }
        persist(concept)
    }

    private func persist(_ concept: Concept) {
        Task { await services.repos.concepts.upsert([concept]) }
    }

    private func generate() async {
        model.startGenerating()
        let kept = Array(model.keptConcepts.prefix(10))
        let questions = kept.isEmpty
            ? []
            : await Pipeline.generate(for: kept, sources: services.repos.sources, llm: services.ai, now: services.clock.now)
        if !questions.isEmpty { await services.repos.questions.add(questions) }
        model.finishGenerating(passed: questions.count, attempted: attemptedQuestionCount(for: kept))
        ScreenReady.log(["E4"])
    }

    /// How many questions `Pipeline.generate` actually tried to write, so "M dropped" counts only
    /// wall failures: a concept is skipped outright (not attempted) when its source is stale or has
    /// no passages, and precedents get a third, clause-clinic format.
    private func attemptedQuestionCount(for kept: [Concept]) -> Int {
        guard let source = model.source, !model.passages.isEmpty,
              !Staleness.isStale(source, now: services.clock.now) else { return 0 }
        let attempted = kept.filter { $0.status != .stale && $0.status != .retired }
        return attempted.count * (source.type == .precedent ? 3 : 2)
    }

    // MARK: - Load

    /// Reuses Settings' 30-day rule (`AcknowledgementStatus`) rather than a copy of it.
    private func acknowledgementLapsed() async -> Bool {
        let ack = await services.repos.settings.currentAck()
        switch AcknowledgementStatus.compute(ack: ack, now: services.clock.now) {
        case .missing, .lapsed: return true
        case .valid, .expiringSoon: return false
        }
    }

    private func startIfAcknowledged() async {
        if await acknowledgementLapsed() {
            model.needsAcknowledgement()
            showAckSheet = true
        } else {
            await beginFlow()
        }
    }

    /// Runs however the sheet closed (acknowledged, or swiped away): re-check and continue or wait.
    private func ackSheetDismissed() async {
        guard model.phase == .needsAcknowledgement else { return }
        if !(await acknowledgementLapsed()) {
            model.resumeLoading()
            await beginFlow()
        }
    }

    private func beginFlow() async {
        await load()
        await applyScreenState()
    }

    private func load() async {
        guard let source = await services.repos.sources.sources().first(where: { $0.id == sourceId }) else {
            model.finishLoad(source: nil, passages: [], proposals: [], aliases: [])
            return
        }
        let passages = await services.repos.sources.passages(sourceId: sourceId)
        let aliases = await services.repos.matters.aliases()
        let proposals = await Pipeline.extractConcepts(source: source, passages: passages, llm: services.ai)
        model.finishLoad(source: source, passages: passages, proposals: proposals, aliases: aliases)
    }

    /// `-screen E4[:edit|:summary]` (architecture §14): the hosted view reads its own `:<state>`.
    private func applyScreenState() async {
        guard LaunchArgs.isScreen("E4") else { return }
        switch LaunchArgs.screen?.state {
        case "edit":
            handleEdit()
        case "summary":
            let kept = model.keepAllForDemo()
            if !kept.isEmpty { await services.repos.concepts.upsert(kept) }
            await generate()
        default:
            ScreenReady.log(["E4"])
        }
    }
}
