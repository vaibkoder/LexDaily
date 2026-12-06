import SwiftUI
import LexCore

// B7 "Explain it simply" (explain-it format). Lex plays the client and asks the prompt
// (`LexTalkRow`); the answer is capped in sentences, read from the prompt's own wording
// ("no more than four plain-English sentences" → 4). Reuses B5's graded sheet.
struct ExplainItView: View {
    let item: SessionItem
    let onDone: (ItemOutcome) -> Void

    @Environment(AppServices.self) private var services

    @State private var answer = ""
    @State private var phase: FreeTextPhase = .answering
    @State private var gradeState: FreeTextGradeState?
    @State private var redactedAnswer: RedactedText?
    @State private var sourcesById: [String: Source] = [:]
    @State private var showAckSheet = false
    @State private var showDictateTip = false
    private let startedAt = Date()

    private var sentenceCap: Int { FreeTextGrading.sentenceCap(fromPrompt: item.question.prompt) }
    private var wordCount: Int { FreeTextGrading.wordCount(answer) }
    private var canCheck: Bool { wordCount >= 1 && phase == .answering }

    var body: some View {
        Group {
            if phase == .graded, let gradeState {
                FreeTextGradedSheet(
                    question: item.question,
                    state: gradeState,
                    submittedAnswer: redactedAnswer?.value,
                    sources: sourcesById,
                    onToggleHit: toggleHit,
                    onDispute: { self.gradeState?.disputed = true },
                    onFlag: { reason in self.gradeState?.flag = reason },
                    onContinue: finish
                )
            } else {
                answering
            }
        }
        .task { await onAppearLoad() }
        .sheet(isPresented: $showAckSheet) {
            AcknowledgementSheet(onDone: {
                showAckSheet = false
                Task { await check() }
            })
        }
        .alert("Dictate", isPresented: $showDictateTip) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Tap the mic on your keyboard to dictate your answer.")
        }
        .screenReady("B7")
    }

    private var answering: some View {
        VStack(spacing: LexSpacing.lg) {
            ScrollView {
                VStack(alignment: .leading, spacing: LexSpacing.lg) {
                    Text("Explain it simply").font(LexFont.heading).foregroundStyle(Color.lexText)
                    LexTalkRow(text: item.question.prompt, pose: .default)
                    TextAreaAnswer(text: $answer,
                                  metaLabel: "\(FreeTextGrading.sentenceCount(answer)) / \(sentenceCap) sentences",
                                  onDictate: { showDictateTip = true })
                }
            }
            if phase == .grading {
                LexTalkRow(text: "Lex is checking…", pose: .think, mascotSize: 40)
            }
            Button(phase == .grading ? "Checking…" : "Check") { Task { await check() } }
                .buttonStyle(.chunky(canCheck ? .green : .disabled))
                .disabled(!canCheck)
        }
        .padding(LexSpacing.gutter)
        .background(Color.lexBackground)
    }

    private func onAppearLoad() async {
        let sources = await services.repos.sources.sources()
        sourcesById = Dictionary(sources.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        await applyScreenState()
    }

    private func check() async {
        guard wordCount >= 1 else { return }
        phase = .grading
        let aliases = await services.repos.matters.aliases()
        do {
            let (state, redacted) = try await FreeTextGrading.grade(
                question: item.question, answer: answer, aliases: aliases, ai: services.ai)
            gradeState = state
            redactedAnswer = redacted
            phase = .graded
        } catch {
            if case AIError.acknowledgementLapsed = error {
                phase = .answering
                showAckSheet = true
                return
            }
            NSLog("[FreeText] B7 grading fallback: %@", String(describing: error))
            redactedAnswer = Redactor.redact(answer, aliases: aliases, extraTerms: [], keepOriginal: []).redacted
            gradeState = FreeTextGrading.selfGrade()
            phase = .graded
        }
    }

    private func toggleHit(_ index: Int) {
        guard gradeState != nil else { return }
        if gradeState!.hits.contains(index) { gradeState!.hits.remove(index) } else { gradeState!.hits.insert(index) }
        if gradeState!.grader != .selfGraded { gradeState!.overridden = true }
    }

    private func finish() {
        guard let gradeState else { return }
        let activeSeconds = min(Int(Date().timeIntervalSince(startedAt)), 600)
        onDone(ItemOutcome(confidence: nil,
                           response: redactedAnswer?.value,
                           grader: gradeState.grader,
                           rubricHits: gradeState.hits.sorted(),
                           overridden: gradeState.overridden,
                           disputed: gradeState.disputed,
                           flag: gradeState.flag,
                           activeSeconds: activeSeconds))
    }

    // MARK: - `-screen B7[:green|orange|red]` (the graded states share B5's sheet)

    private func applyScreenState() async {
        guard let screen = LaunchArgs.screen, screen.id == "B7" else { return }
        answer = "You're a data intermediary for the processing the contract instructs, so you only have to " +
            "protect it, not keep it too long, and tell us fast about a breach. Pooling it to build your own " +
            "benchmarking feature is your own purpose, so for that use you become a full organisation with " +
            "every duty, and you'll need your own basis to use it."
        if let state = screen.state, ["green", "orange", "red"].contains(state) {
            let redacted = Redactor.redact(answer, aliases: [], extraTerms: [], keepOriginal: []).redacted
            redactedAnswer = redacted
            gradeState = FreeTextDemoGrades.grade(state, total: item.question.rubric.count, answer: redacted.value,
                                                  evidence: FreeTextDemoGrades.clauses(of: redacted.value))
            phase = .graded
        }
    }
}
