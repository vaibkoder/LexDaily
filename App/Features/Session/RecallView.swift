import SwiftUI
import LexCore

/// "Recall the rule" (B2, architecture §5.6): confidence-before-reveal, then the model answer, a
/// self-ticked rubric checklist and an FSRS rating the user may override. Also stands in for a
/// `distinguish`-format item with no options (§B3's "without options: reuse RecallView, don't copy
/// it") — `SessionRunnerView`'s format switch routes that case here.
struct RecallView: View {
    let item: SessionItem
    let onDone: (ItemOutcome) -> Void

    @State private var confidence: Confidence?
    @State private var ticked: Set<Int> = []
    @State private var appearedAt = Date()
    @State private var sourceNames: [String: String] = [:]
    @Environment(AppServices.self) private var services

    private var revealed: Bool { confidence != nil }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Recall the rule").font(LexFont.heading).foregroundStyle(Color.lexText)
            Text(item.question.prompt).font(LexFont.prompt).foregroundStyle(Color.lexText)

            if !revealed {
                confidenceSection
            } else {
                Card { QuoteBlock(text: item.question.modelAnswer) }
                Text("Tick what you got").font(LexFont.meta).foregroundStyle(Color.lexTextTertiary)
                Card {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(Array(item.question.rubric.enumerated()), id: \.offset) { index, point in
                            Button { toggle(index) } label: {
                                RubricRow(text: point.point, state: ticked.contains(index) ? .hit : .neutral,
                                         citations: citations(for: point))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                RateButtons(suggested: suggestedRating, onRate: rate)
            }
        }
        .onAppear {
            appearedAt = Date()
            applyScreenArgState()
        }
        .screenReady("B2")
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

    private func citations(for point: RubricPoint) -> [(source: String, locator: String)] {
        var seen = Set<String>()
        return item.question.citations
            .filter { point.cites.contains($0.id) && seen.insert($0.source + "|" + $0.locator).inserted }
            .map { (source: sourceNames[$0.source] ?? $0.source, locator: $0.locator) }
    }

    private func toggle(_ index: Int) {
        if ticked.contains(index) { ticked.remove(index) } else { ticked.insert(index) }
    }

    /// Mirrors §10's hit-ratio thresholds, purely to preselect a `RateButtons` suggestion — the
    /// actual FSRS rating is always computed from `rubricHits`/`confidence` by `RatingMapper`.
    private var suggestedRating: String {
        guard !item.question.rubric.isEmpty else { return "Good" }
        let ratio = Double(ticked.count) / Double(item.question.rubric.count)
        if ratio < 0.5 { return "Again" }
        if ratio < 0.8 { return "Hard" }
        if ratio >= 1, confidence == .sure { return "Easy" }
        return "Good"
    }

    /// `ItemOutcome` has no rating field, so the tapped rating is carried by `rubricHits`: they're
    /// chosen so `RatingMapper` reproduces it (the confidence is sent as chosen).
    private func rate(_ label: String) {
        let seconds = min(Int(Date().timeIntervalSince(appearedAt)), 600)
        let hits = RecallRatingHits.hits(for: label, ticked: ticked, rubricCount: item.question.rubric.count)
        onDone(ItemOutcome(confidence: confidence, grader: .selfGraded, rubricHits: hits,
                           overridden: label != suggestedRating, activeSeconds: seconds))
    }

    /// `-screen B2:revealed` shows the post-reveal state with a representative confidence and ticks.
    private func applyScreenArgState() {
        guard LaunchArgs.isScreen("B2"), LaunchArgs.screen?.state == "revealed" else { return }
        confidence = .thinkSo
        ticked = Set(item.question.rubric.indices)
    }
}

/// Maps B2's tapped rating onto rubric hits that `RatingMapper`'s §10 thresholds turn back into that
/// rating: Again → none; Hard → the fewest points reaching ≥ 50% (and < 80%); Good / Easy → all points
/// (Easy then needs a `sure` confidence, which is left as the user chose it). The user's own ticks are
/// kept whenever they already land on the chosen rating.
private enum RecallRatingHits {
    static func hits(for label: String, ticked: Set<Int>, rubricCount n: Int) -> [Int] {
        guard n > 0 else { return [] }
        let all = Array(0..<n)
        let tickedRatio = Double(ticked.count) / Double(n)
        switch label {
        case "Again":
            return tickedRatio < 0.5 ? ticked.sorted() : []
        case "Hard":
            if tickedRatio >= 0.5, tickedRatio < 0.8 { return ticked.sorted() }
            let k = Int((Double(n) * 0.5).rounded(.up))
            // n == 1 can't express "hard"; fall back to Again (the more conservative review).
            guard Double(k) / Double(n) < 0.8 else { return [] }
            let preferTicked = ticked.sorted() + all.filter { !ticked.contains($0) }
            return preferTicked.prefix(k).sorted()
        default:   // "Good", "Easy"
            return all
        }
    }
}
