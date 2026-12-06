import SwiftUI
import LexCore

// B4 "Spot the issues" (issue-spot format) / B5 "Graded with sources" — this view's own
// answered state (architecture §14: ScreenHost hosts B4 and B5 with the same view). A free-text
// scenario answer, capped at 150 words, graded via `AnswerGrader` with a self-grade fallback.
struct IssueSpotView: View {
    let item: SessionItem
    let onDone: (ItemOutcome) -> Void

    @Environment(AppServices.self) private var services

    @State private var answer = ""
    @State private var confidence: Confidence?
    @State private var phase: FreeTextPhase = .answering
    @State private var gradeState: FreeTextGradeState?
    @State private var redactedAnswer: RedactedText?
    @State private var demoCitationId: String?
    @State private var demoScrollTarget: String?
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
                    onContinue: finish,
                    initialCitationId: demoCitationId,
                    initialScrollTarget: demoScrollTarget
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
        .screenReady("B4", "B5")
    }

    private var answering: some View {
        VStack(spacing: LexSpacing.lg) {
            ScrollView {
                VStack(alignment: .leading, spacing: LexSpacing.lg) {
                    Text("Spot the issues").font(LexFont.heading).foregroundStyle(Color.lexText)
                    promptCard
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

    private var promptCard: some View {
        Card(chunky: true) {
            VStack(alignment: .leading, spacing: 8) {
                if item.question.currency.status == .check {
                    Badge.currency(.check)
                }
                Text(item.question.prompt)
                    .font(LexFont.prompt)
                    .foregroundStyle(Color.lexText)
            }
        }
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
            NSLog("[FreeText] B4 grading fallback: %@", String(describing: error))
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

    // MARK: - `-screen B4[:empty]` / `-screen B5:<green|orange|red|self|citation|bottom|points|knowhow|currency|correction>`

    private func applyScreenState() async {
        guard let screen = LaunchArgs.screen, ["B4", "B5"].contains(screen.id) else { return }
        switch screen.id {
        case "B4":
            if screen.state == "empty" {
                answer = ""
                confidence = nil
            } else {
                answer = Self.demoAnswer
                confidence = .thinkSo
            }
        case "B5":
            // `B5:currency` is hosted with a seed that needs a currency check (ScreenHost), so it gets an
            // answer written for that question.
            answer = screen.state == "currency" ? Self.currencyDemoAnswer : Self.demoAnswer
            confidence = .thinkSo
            if screen.state == "self" {
                // Exercises the real fallback: `-noAI` makes `AIGate` throw `.offline`, so `check()`
                // takes the same self-grade path a real offline/no-key user would.
                await check()
                if gradeState?.isSelfGraded == true, !item.question.rubric.isEmpty {
                    gradeState?.hits.insert(0)
                }
            } else {
                redactedAnswer = Redactor.redact(answer, aliases: [], extraTerms: [], keepOriginal: []).redacted
                gradeState = FreeTextDemoGrades.grade(screen.state, total: item.question.rubric.count,
                                                      answer: redactedAnswer?.value ?? answer,
                                                      evidence: Self.demoEvidence)
                if screen.state == "citation" { demoCitationId = longestTitledCitation()?.id }
                demoScrollTarget = switch screen.state {
                case "bottom", "currency": "end"
                case "points": "assessment"
                case "knowhow": firstOwnNotesPoint().map { "point-\($0)" }
                default: nil
                }
                phase = .graded
            }
        default: break
        }
    }

    /// The first key point citing the user's own knowhow (`SourceType.ownNotes`), for `B5:knowhow`.
    private func firstOwnNotesPoint() -> Int? {
        item.question.rubric.firstIndex { point in
            item.question.citations.contains { point.cites.contains($0.id) && sourcesById[$0.source]?.type == .ownNotes }
        }
    }

    /// The cited source with the longest title — the hardest case for the citation sheet's wrapping.
    private func longestTitledCitation() -> Citation? {
        item.question.citations.max { a, b in
            (sourcesById[a.source]?.title.count ?? 0) < (sourcesById[b.source]?.title.count ?? 0)
        }
    }

    private static let demoAnswer = "Choosing who to retrench is an evaluative purpose, so HR needs no consent to " +
        "score staff. Outplacement falls within para 10, but HR must still notify the purpose under s 20(4). The " +
        "scores and comments are exempt from access as opinion data kept for an evaluative purpose. HR must still " +
        "provide the other data, notify the rejection and preserve a copy."

    /// Per rubric point of the first issue-spot seed (pdpa-04): the words of `demoAnswer` a grader would quote.
    private static let demoEvidence = [
        "Choosing who to retrench is an evaluative purpose",
        "Outplacement falls within para 10, but HR must still notify the purpose",
        "The scores and comments are exempt from access as opinion data",
        "HR must still provide the other data, notify the rejection and preserve a copy",
    ]

    /// `B5:currency` hosts the first seed needing a currency check (also pdpa-04): a weak answer, graded red.
    private static let currencyDemoAnswer = "HR needs every employee's consent before scoring them, and staff can " +
        "always see their own scores."
}
