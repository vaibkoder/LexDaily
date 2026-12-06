import SwiftUI
import LexCore

/// C1 Knowhow notebook — the Knowhow tab's root (architecture §5.6, §14): browse/search saved notes,
/// capture a new one (C2, via the FAB), and open a note's practice questions (C3).
///
/// The C2 draft lives here, in memory only (invariant 3: unredacted text never touches disk), so ✕ →
/// "Keep draft" and reopening shows the same text. Saving never navigates into C3: it closes the
/// sheet, says "Saved to Knowhow" (only after `nuggets.add` returned), and prepares practice in the background.
struct KnowhowHome: View {
    @Environment(AppServices.self) var services
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State var nuggets: [Nugget] = []
    @State var matters: [Matter] = []
    @State var questions: [Question] = []
    @State var aliases: [AliasEntry] = []
    @State var loaded = false

    @State private var searchText = ""
    @State private var filter = "All"
    /// The kept draft (nil = none). `presentedForm` is what the sheet is showing right now.
    @State var draft: NuggetFormModel?
    @State var presentedForm: NuggetFormModel?
    @State var showSaved = false
    @State var questionsTarget: NuggetQuestionsTarget?

    private let practice = KnowhowPracticeQueue.shared
    private var filters: [String] { ["All"] + NuggetFormModel.categories }

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Knowhow")
                .navigationDestination(item: $questionsTarget) { target in
                    NuggetQuestionsView(nugget: target.nugget, forceNone: target.forceNone)
                }
        }
        .task {
            await load()
            await handleScreenJump()
        }
        .onChange(of: questionsTarget == nil) { _, popped in
            if popped { Task { await load() } }   // back from C3: refresh the practice counts
        }
        .onChange(of: practice.preparing) { _, _ in
            Task { questions = await services.repos.questions.all() }   // a background run finished
        }
        .sheet(item: $presentedForm, onDismiss: dropEmptyDraft) { model in
            NuggetFormView(model: model, matters: matters,
                           onSave: { Task { await save(model) } },
                           onClose: { keep in close(keepDraft: keep) })
        }
        .screenReady("C1")
    }

    @ViewBuilder private var content: some View {
        if !loaded {
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ZStack(alignment: .bottomTrailing) {
                ScrollView {
                    VStack(alignment: .leading, spacing: LexSpacing.lg) {
                        if showSaved { KnowhowSavedBanner() }
                        if let draft, presentedForm == nil, draft.hasText {
                            KnowhowDraftCard(onContinue: openForm)
                        }
                        if nuggets.isEmpty {
                            emptyState
                        } else {
                            searchCard
                            filterRow
                            list
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(LexSpacing.gutter)
                    .padding(.bottom, 80)
                }
                .background(Color.lexBoard)
                FAB(action: openForm)
                    .accessibilityLabel(draft?.hasText == true ? "Continue your draft note" : "New knowhow")
                    .padding(.trailing, LexSpacing.gutter)
            }
        }
    }

    /// No notes at all (or `-screen C1:empty`): Lex plus one line, and the FAB stays put.
    private var emptyState: some View {
        LexTalkRow(text: "No knowhow yet. Save a thought when a clause lands, and it can come back as practice.",
                   pose: .think, mascotSize: 72)
            .padding(.top, LexSpacing.lg)
    }

    @ViewBuilder private var list: some View {
        if filteredNuggets.isEmpty {
            Card {
                Text("No notes match.").font(LexFont.body).foregroundStyle(Color.lexTextSecondary)
            }
        } else {
            ForEach(filteredNuggets) { nugget in
                let status = practice.status(for: nugget, questions: questions)
                Button {
                    questionsTarget = NuggetQuestionsTarget(nugget: nugget)
                } label: {
                    NuggetCard(title: NuggetDisplay.title(for: nugget), tags: NuggetDisplay.tags(for: nugget, matters: matters),
                               meta: NuggetDisplay.dayLabel(nugget.createdAt), status: status.text, statusIcon: status.icon)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var searchCard: some View {
        Card {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(Color.lexTextTertiary)
                    .accessibilityHidden(true)
                TextField("Search \(nuggets.count) note\(nuggets.count == 1 ? "" : "s")", text: $searchText)
                    .font(LexFont.reading)
            }
        }
    }

    private var filterRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(filters, id: \.self) { f in
                    Button { filter = f } label: { Pill(f, isOn: filter == f, icon: filter == f ? "checkmark" : nil) }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(filter == f ? .isSelected : [])
                }
            }
        }
    }

    private var filteredNuggets: [Nugget] {
        nuggets
            .filter { filter == "All" || ($0.tags.dealType ?? "").caseInsensitiveCompare(filter) == .orderedSame }
            .filter { searchText.trimmingCharacters(in: .whitespaces).isEmpty || matches($0, searchText) }
    }

    private func matches(_ nugget: Nugget, _ query: String) -> Bool {
        [nugget.whatHappened, nugget.whatWorked, nugget.wording ?? "", nugget.caveats ?? "",
         nugget.sourceNote ?? "", nugget.tags.clauseFamily ?? ""]
            .contains { $0.range(of: query, options: .caseInsensitive) != nil }
    }

    // MARK: - Draft, save, close

    func openForm() {
        if draft == nil { draft = NuggetFormModel(aliases: aliases) }
        presentedForm = draft
    }

    /// The one save path (the Save button and the DEBUG states). Success only after `nuggets.add` returned.
    func save(_ model: NuggetFormModel) async {
        guard let nugget = await model.save(to: services.repos.nuggets, now: services.clock.now) else { return }
        presentedForm = nil
        draft = nil
        await load()
        confirmSaved()
        practice.start(nugget, services: services)
    }

    private func close(keepDraft: Bool) {
        if !keepDraft { draft = nil }
        presentedForm = nil
    }

    private func dropEmptyDraft() {
        if let draft, !draft.hasText { self.draft = nil }
    }

    private func confirmSaved() {
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { showSaved = true }
        AccessibilityNotification.Announcement("Saved to Knowhow").post()
        guard LaunchArgs.screen?.tag != "C2:saved" else { return }   // DEBUG: keep it on screen for the shot
        Task {
            try? await Task.sleep(for: .seconds(4))
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { showSaved = false }
        }
    }

    // MARK: - Load

    func load() async {
        async let n = services.repos.nuggets.all()
        async let m = services.repos.matters.matters()
        async let q = services.repos.questions.all()
        async let a = services.repos.matters.aliases()
        // `-screen C1:empty` shows the no-notes empty state (display-only).
        nuggets = LaunchArgs.screen?.tag == "C1:empty" ? [] : await n.sorted { $0.createdAt > $1.createdAt }
        matters = await m
        questions = await q
        aliases = await a
        loaded = true
    }
}

/// `.navigationDestination(item:)` wrapper for C3 — identity by nugget id, plus the `-screen C3:none` flag.
struct NuggetQuestionsTarget: Identifiable, Hashable {
    let nugget: Nugget
    var forceNone = false
    var id: String { nugget.id }
}
