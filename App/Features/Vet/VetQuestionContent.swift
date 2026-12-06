import SwiftUI
import LexCore

/// The read-only body of the vetting detail: everything the user needs to judge the question, in full
/// (no truncation). Citations open the usual source sheet.
struct VetQuestionContent: View {
    let question: Question
    let sources: [String: Source]
    let onOpenCitation: (Citation) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: LexSpacing.xl) {
            promptBlock
            if let options = question.options, !options.isEmpty { optionsBlock(options) }
            section("Model answer") {
                Text(question.modelAnswer).lexReadingStyle().foregroundStyle(Color.lexText)
            }
            section("Rubric") { rubricBlock }
            section("Citations") { citationsBlock }
            section("Currency") { currencyBlock }
            meta
        }
    }

    // MARK: - Blocks

    private var promptBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("\(question.domain) · \(question.topic)")
                .font(LexFont.eyebrow).lexEyebrowStyle().foregroundStyle(Color.lexTextSecondary)
            Text(question.prompt).lexReadingStyle(LexFont.prompt).foregroundStyle(Color.lexText)
            if let clause = question.clause, !clause.isEmpty {
                DocClauseCard(caption: "Clause", text: clause, accent: .red)
            }
        }
    }

    private func optionsBlock(_ options: [String]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(options.enumerated()), id: \.offset) { i, text in
                OptionRow(letter: letter(i), text: text, state: i == question.answerIndex ? .correct : .idle)
            }
            if let answer = question.answerIndex {
                Label("Correct answer: \(letter(answer))", systemImage: "checkmark.circle.fill")
                    .font(LexFont.meta).foregroundStyle(Color.lexGreenText)
            }
        }
    }

    private var rubricBlock: some View {
        KeyPointList(rows: question.rubric.map { point in
            RubricRow(text: point.point, state: .neutral, citations: point.cites.compactMap { id in
                question.citations.first { $0.id == id }.map { (source: label(for: $0), locator: $0.locator) }
            })
        })
    }

    private var citationsBlock: some View {
        LexFlowLayout {
            ForEach(question.citations, id: \.id) { c in
                Button { onOpenCitation(c) } label: {
                    CitationChip(sourceLabel: label(for: c), locator: c.locator,
                                 isOwnNotes: sources[c.source]?.type == .ownNotes, showsDisclosure: true)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var currencyBlock: some View {
        VStack(alignment: .leading, spacing: 6) {
            Badge.currency(badgeStatus)
            Text(question.currency.note).font(LexFont.metaReading).foregroundStyle(Color.lexTextSecondary)
        }
    }

    private var meta: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Question \(question.id)")
            Text("Origin: \(originText)")
            if let reason = question.retiredReason { Text("Retired: \(reason)") }
        }
        .font(LexFont.meta).foregroundStyle(Color.lexTextTertiary)
    }

    // MARK: - Helpers

    private func section<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(LexFont.eyebrow).lexEyebrowStyle().foregroundStyle(Color.lexTextSecondary)
            content()
        }
    }

    private func letter(_ i: Int) -> String { String(UnicodeScalar(UInt8(65 + i % 26))) }

    private func label(for c: Citation) -> String { sources[c.source]?.shortName ?? c.source }

    private var badgeStatus: Badge.Status {
        switch question.currency.status {
        case .current: .current
        case .check: .check
        case .stale: .stale
        }
    }

    private var originText: String {
        switch question.origin {
        case nil, .seed?: "seed"
        case let .generated(model, promptVersion)?: "generated (\(model), prompt \(promptVersion))"
        case let .nugget(nuggetId)?: "from knowhow nugget \(nuggetId)"
        }
    }
}
