import SwiftUI
import LexCore

/// C3 A note's practice questions. Generation runs through `KnowhowPracticeQueue` (idempotent, and it
/// joins a background run already started by C2's save), then the grounding wall as for any library
/// source. Never throws: "none passed the checks" is a real, reachable state; a gate/network failure
/// says so instead (and a lapsed ack opens the renew sheet). Tapping a question opens the inspect/edit sheet.
struct NuggetQuestionsView: View {
    let nugget: Nugget
    /// `-screen C3:none`: shows the empty state without spending an AI call at all.
    var forceNone = false

    @Environment(\.dismiss) private var dismiss
    @Environment(AppServices.self) private var services

    @State private var matters: [Matter] = []
    @State private var questions: [Question] = []
    @State private var isLoading = true
    @State private var result: KnowhowPracticeResult?
    @State private var showAckSheet = false
    @State private var inspecting: NuggetInspectTarget?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: LexSpacing.lg) {
                TopBar(leading: .back, onLeading: { dismiss() }, progress: nil, title: "Your note")
                NuggetNoteSummary(nugget: nugget, tags: NuggetDisplay.tags(for: nugget, matters: matters))

                Text("Practice from your note \u{00B7} your knowhow, not legal authority")
                    .font(LexFont.label)
                    .foregroundStyle(Color.lexText)
                    .accessibilityAddTraits(.isHeader)

                if isLoading {
                    HStack(spacing: LexSpacing.sm) {
                        ProgressView()
                        Text("Preparing practice\u{2026}").font(LexFont.metaReading).foregroundStyle(Color.lexTextSecondary)
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, LexSpacing.xl)
                } else if questions.isEmpty {
                    LexTalkRow(text: emptyMessage, pose: .think)
                    if canRetry {
                        Button("Try again") { Task { await generate() } }
                            .buttonStyle(.chunky(.ghost, size: .small))
                    }
                } else {
                    Text("Tap a question to check it, edit it or remove it from practice.")
                        .font(LexFont.metaReading).foregroundStyle(Color.lexTextSecondary)
                    ForEach(questions) { question in
                        Button { inspecting = NuggetInspectTarget(question: question) } label: { questionCard(question) }
                            .buttonStyle(.plain)
                    }
                    Label("These questions are already in your practice.", systemImage: "checkmark.circle")
                        .font(LexFont.metaReading).foregroundStyle(Color.lexTextSecondary)
                }

                Button("Done", action: { dismiss() })
                    .buttonStyle(.chunky(.blue))
            }
            .padding(LexSpacing.gutter)
        }
        .background(Color.lexBoard)
        .toolbar(.hidden, for: .navigationBar)
        .task { await load() }
        .sheet(isPresented: $showAckSheet) {
            AcknowledgementSheet(onDone: {
                showAckSheet = false
                Task { await generate() }   // renewed: retry the generation
            })
        }
        .sheet(item: $inspecting) { target in
            NuggetQuestionInspectSheet(question: target.question, nugget: nugget, startEditing: target.startEditing,
                                       onChanged: { Task { await refresh() } })
        }
        .screenReady("C3")
    }

    private func questionCard(_ question: Question) -> some View {
        Card {
            VStack(alignment: .leading, spacing: LexSpacing.sm) {
                HStack {
                    NuggetQuestionFormatBadge(format: question.format)
                    Spacer()
                    Image(systemName: "chevron.right").foregroundStyle(Color.lexTextTertiary).accessibilityHidden(true)
                }
                Text(question.prompt).lexReadingStyle().foregroundStyle(Color.lexText)
                    .fixedSize(horizontal: false, vertical: true)
                if let citation = question.citations.first {
                    CitationChip(sourceLabel: "Your note", locator: citation.locator, isHighlighted: true)
                }
            }
        }
    }

    /// Honest copy for an empty list. `.badOutput` is the checks' domain, so it reads as "none passed".
    private var emptyMessage: String {
        if result?.allRemoved == true { return "You removed this note\u{2019}s practice questions." }
        switch result?.error {
        case .noKey?: return "No practice questions yet \u{2014} add your API key in Settings to prepare them."
        case .acknowledgementLapsed?: return "No practice questions yet \u{2014} renew your 30-day acknowledgement to prepare them."
        case .offline?: return "Offline \u{2014} no practice questions yet. Try again."
        case .rateLimited?, .server?: return "Couldn\u{2019}t reach Lex just now \u{2014} try again."
        case .badOutput?, nil:
            return "None passed the checks. Try adding more detail (context, exact wording) in a new note."
        }
    }

    private var canRetry: Bool {
        switch result?.error {
        case .offline?, .rateLimited?, .server?, .acknowledgementLapsed?: return true
        default: return false
        }
    }

    // MARK: - Load / generate

    private func load() async {
        matters = await services.repos.matters.matters()
        if forceNone {
            result = KnowhowPracticeResult(questions: [], error: nil)
            isLoading = false
            return
        }
        await generate()
        // DEBUG `-screen C3:inspect` / `C3:edit`: open the first question's sheet.
        if let first = questions.first, let state = LaunchArgs.screen?.state, LaunchArgs.isScreen("C3"),
           state == "inspect" || state == "edit" {
            inspecting = NuggetInspectTarget(question: first, startEditing: state == "edit")
        }
    }

    private func generate() async {
        isLoading = true
        let r = await KnowhowPracticeQueue.shared.run(nugget, services: services)
        result = r
        questions = r.questions
        isLoading = false
        if r.error == .acknowledgementLapsed { showAckSheet = true }
    }

    /// After an edit or a removal: re-read this note's live questions (no generation).
    private func refresh() async {
        let mine = NuggetDisplay.questions(for: nugget, in: await services.repos.questions.all())
        questions = mine.filter { $0.retiredReason == nil }
        if questions.isEmpty, !mine.isEmpty { result = KnowhowPracticeResult(questions: [], error: nil, allRemoved: true) }
    }
}

/// `.sheet(item:)` wrapper for the inspect sheet.
struct NuggetInspectTarget: Identifiable {
    let question: Question
    var startEditing = false
    var id: String { question.id }
}

/// "Hypothetical" / "Recall" tag for a practice question.
struct NuggetQuestionFormatBadge: View {
    let format: QuestionFormat

    var body: some View {
        format == .issueSpot
            ? Badge("Hypothetical", tint: .lexBlueText, tintLight: .lexBlueLight)
            : Badge("Recall", tint: .lexGreenText, tintLight: .lexGreenLight)
    }
}
