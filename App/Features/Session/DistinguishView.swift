import SwiftUI
import LexCore

/// "Which is right?" (B3, architecture §5.6): confidence before the MCQ (00-master.md's "Prototype
/// gaps" decision, matching B2), then options, then a green/red `FeedbackSheet` — red for a wrong
/// pick (00-master.md: "wrong or zero-hit answers get a red FeedbackSheet"). Only rendered for a
/// `distinguish` item that has options; `SessionRunnerView` routes an option-less one to `RecallView`.
struct DistinguishView: View {
    let item: SessionItem
    let onDone: (ItemOutcome) -> Void

    @State private var confidence: Confidence?
    @State private var selected: Int?
    @State private var appearedAt = Date()
    @State private var sourceNames: [String: String] = [:]
    @Environment(AppServices.self) private var services

    private var options: [String] { item.question.options ?? [] }
    private var answered: Bool { selected != nil }
    private var isCorrect: Bool { selected == item.question.answerIndex }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Which is right?").font(LexFont.heading).foregroundStyle(Color.lexText)
            Text(item.question.prompt).font(LexFont.prompt).foregroundStyle(Color.lexText)

            if confidence == nil {
                confidenceSection
            } else {
                VStack(spacing: 8) {
                    ForEach(Array(options.enumerated()), id: \.offset) { index, text in
                        Button { select(index) } label: {
                            OptionRow(letter: letter(index), text: text, state: rowState(index))
                        }
                        .buttonStyle(.plain)
                        .allowsHitTesting(!answered)   // not `.disabled`: that greys out the correct row too
                    }
                }
                if answered {
                    if !citationsForAnswer.isEmpty {
                        LexFlowLayout {
                            ForEach(Array(citationsForAnswer.enumerated()), id: \.offset) { _, c in
                                CitationChip(sourceLabel: sourceNames[c.source] ?? c.source, locator: c.locator, isHighlighted: true)
                            }
                        }
                    }
                    FeedbackSheet(tone: isCorrect ? .green : .red,
                                 title: isCorrect ? "Nicely done!" : "Not this time",
                                 message: item.question.modelAnswer,
                                 action: finish)
                }
            }
        }
        .onAppear {
            appearedAt = Date()
            applyScreenArgState()
        }
        .screenReady("B3")
        .task { sourceNames = await SessionSourceNames.load(services) }
    }

    private var confidenceSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("How sure are you?").font(LexFont.body).foregroundStyle(Color.lexTextSecondary)
            LexFlowLayout(spacing: 8, lineSpacing: 8) {
                ForEach(SessionConfidence.all, id: \.self) { c in
                    Button { confidence = c } label: {
                        Pill(SessionConfidence.label(c), isOn: confidence == c)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var citationsForAnswer: [(source: String, locator: String)] {
        // Two quotes from the same page would render as twin chips, so dedupe by source + locator.
        var seen = Set<String>()
        return item.question.citations
            .filter { seen.insert($0.source + "|" + $0.locator).inserted }
            .prefix(2).map { (source: $0.source, locator: $0.locator) }
    }

    private func letter(_ index: Int) -> String {
        String(UnicodeScalar(UInt8(65 + index)))
    }

    private func rowState(_ index: Int) -> OptionRow.State {
        guard answered else { return .idle }
        if index == item.question.answerIndex { return .correct }
        return index == selected ? .wrong : .dim
    }

    private func select(_ index: Int) {
        guard !answered else { return }
        selected = index
    }

    private func finish() {
        let seconds = min(Int(Date().timeIntervalSince(appearedAt)), 600)
        onDone(ItemOutcome(confidence: confidence, response: selected.map(String.init), grader: .auto,
                           rubricHits: [], mcqCorrect: isCorrect, activeSeconds: seconds))
    }

    /// `-screen B3:correct` / `-screen B3:wrong` pick the right/first-wrong option so the sheet shows.
    private func applyScreenArgState() {
        guard LaunchArgs.isScreen("B3"), let state = LaunchArgs.screen?.state else { return }
        confidence = .thinkSo
        switch state {
        case "correct": selected = item.question.answerIndex
        case "wrong": selected = options.indices.first { $0 != item.question.answerIndex }
        default: break
        }
    }
}
