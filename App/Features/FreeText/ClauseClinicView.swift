import SwiftUI
import LexCore

// B6 "Fix the clause" (clause-clinic format). Same free-text flow as B4, but the prompt is
// paired with the clause under review (`DocClauseCard`, red border). Reuses B5's graded sheet
// (00-master.md decisions: "Clause clinic reuses B5's graded sheet").
struct ClauseClinicView: View {
    let item: SessionItem
    let onDone: (ItemOutcome) -> Void

    @Environment(AppServices.self) private var services

    @State private var answer = ""
    @State private var confidence: Confidence?
    @State private var phase: FreeTextPhase = .answering
    @State private var gradeState: FreeTextGradeState?
    @State private var redactedAnswer: RedactedText?
    @State private var sourcesById: [String: Source] = [:]
    @State private var showAckSheet = false
    @State private var showDictateTip = false
    private let startedAt = Date()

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
        .screenReady("B6")
    }

    private var answering: some View {
        VStack(spacing: LexSpacing.lg) {
            ScrollView {
                VStack(alignment: .leading, spacing: LexSpacing.lg) {
                    Text("Fix the clause").font(LexFont.heading).foregroundStyle(Color.lexText)
                    Text(item.question.prompt)
                        .font(LexFont.prompt)
                        .foregroundStyle(Color.lexText)
                    DocClauseCard(caption: "Clause under review",
                                 text: item.question.clause ?? item.question.prompt,
                                 accent: .red)
                    confidenceRow
                    TextAreaAnswer(text: $answer,
                                  metaLabel: "\(wordCount) / \(FreeTextGrading.wordCap) words",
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

    private var confidenceRow: some View {
        HStack(spacing: 8) {
            ForEach(Confidence.allCases, id: \.self) { c in
                Button { confidence = c } label: {
                    Pill(Self.label(for: c), isOn: confidence == c)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private static func label(for c: Confidence) -> String {
        switch c {
        case .sure: return "Sure"
        case .thinkSo: return "Think so"
        case .guessing: return "Guessing"
        }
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
            NSLog("[FreeText] B6 grading fallback: %@", String(describing: error))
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
        onDone(ItemOutcome(confidence: confidence,
                           response: redactedAnswer?.value,
                           grader: gradeState.grader,
                           rubricHits: gradeState.hits.sorted(),
                           overridden: gradeState.overridden,
                           disputed: gradeState.disputed,
                           flag: gradeState.flag,
                           activeSeconds: activeSeconds))
    }

    // MARK: - `-screen B6[:green|orange|red]` (the graded states share B5's sheet)

    private func applyScreenState() async {
        guard let screen = LaunchArgs.screen, screen.id == "B6" else { return }
        answer = "Tie 12.1 to s 24, strike the own-purpose licence in 12.2, move 12.3 to notice on suspicion " +
            "rather than after root-cause, and name the overseas hosting countries."
        confidence = .thinkSo
        if let state = screen.state, ["green", "orange", "red"].contains(state) {
            let redacted = Redactor.redact(answer, aliases: [], extraTerms: [], keepOriginal: []).redacted
            redactedAnswer = redacted
            gradeState = FreeTextDemoGrades.grade(state, total: item.question.rubric.count, answer: redacted.value,
                                                  evidence: FreeTextDemoGrades.clauses(of: redacted.value))
            phase = .graded
        }
    }
}
