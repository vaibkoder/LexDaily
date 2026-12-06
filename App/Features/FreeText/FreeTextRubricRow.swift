import SwiftUI
import LexCore

// RD3 — one key point on the B5–B7 review, readable without expanding anything: a status in words +
// icon (Covered / Missing / Not ticked), the rubric point, then either the learner's own words the grader
// matched ("You wrote: …") or, for a point not covered, the source quotes that support it, each joined to
// its tappable citation chip. Own notes carry a "not legal authority" line. A trailing text button lets
// the learner override the AI (or tick, when self-grading).
// "Needs correction" = the grader found the point addressed but stated differently; the row shows the
// learner's own conflicting words next to what the sources say (never model-written correction text).

enum FreeTextPointStatus {
    case covered, needsCorrection, missing, unticked

    var word: String {
        switch self {
        case .covered: return "Covered"
        case .needsCorrection: return "Needs correction"
        case .missing: return "Missing"
        case .unticked: return "Not ticked"
        }
    }

    var icon: String {
        switch self {
        case .covered: return "checkmark.circle.fill"
        case .needsCorrection: return "exclamationmark.triangle.fill"
        case .missing: return "exclamationmark.circle.fill"
        case .unticked: return "circle"
        }
    }

    var tint: Color {
        switch self {
        case .covered: return .lexGreenText
        case .needsCorrection: return .lexOrangeText
        case .missing: return .lexRedText
        case .unticked: return .lexTextSecondary
        }
    }
}

struct FreeTextRubricRow: View {
    var point: RubricPoint
    var citations: [Citation]
    var sources: [String: Source]
    var status: FreeTextPointStatus
    /// The grader's quote from the learner's answer: what made a covered point, or the conflicting words
    /// of a point that needs correction.
    var evidence: String?
    var isSelfGraded: Bool
    var onToggle: () -> Void
    var onOpenCitation: (Citation) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            statusLine
            Text(point.point)
                .lexReadingStyle()
                .foregroundStyle(Color.lexText)
                .fixedSize(horizontal: false, vertical: true)
            switch status {
            case .covered:
                coveredDetail
                chipRow
            case .needsCorrection:
                if let evidence, !evidence.isEmpty { youWrote(evidence) }
                supportingQuotes
            case .missing, .unticked:
                supportingQuotes
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Status

    private var statusLine: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline) {
                statusLabel
                Spacer(minLength: 8)
                toggleButton
            }
            VStack(alignment: .leading, spacing: 4) {
                statusLabel
                toggleButton
            }
        }
    }

    private var statusLabel: some View {
        Label(status.word, systemImage: status.icon)
            .font(LexFont.label)
            .foregroundStyle(status.tint)
    }

    private var toggleTitle: String {
        switch (isSelfGraded, status) {
        case (true, .covered): return "Untick"
        case (true, _): return "Tick as covered"
        case (false, .covered): return "Mark as missing"
        case (false, _): return "I covered this"
        }
    }

    private var toggleButton: some View {
        Button(toggleTitle, action: onToggle)
            .font(LexFont.meta)
            .foregroundStyle(Color.lexBlueText)
            .buttonStyle(.plain)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
    }

    // MARK: - Covered

    private func youWrote(_ words: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("You wrote:").font(LexFont.meta).foregroundStyle(Color.lexTextSecondary)
            Text("“\(words)”")
                .lexReadingStyle()
                .italic()
                .foregroundStyle(Color.lexText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.lexSurface2, in: RoundedRectangle(cornerRadius: LexRadius.xs, style: .continuous))
    }

    @ViewBuilder private var coveredDetail: some View {
        if let evidence, !evidence.isEmpty {
            youWrote(evidence)
        } else {
            Text(isSelfGraded ? "Ticked by you." : "Marked covered by you — the grader didn't find it in your answer.")
                .lexReadingStyle(LexFont.metaReading)
                .foregroundStyle(Color.lexTextSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var chipRow: some View {
        LexFlowLayout {
            ForEach(distinctCitations, id: \.self) { citation in
                chipButton(citation)
            }
        }
    }

    // MARK: - Missing / not ticked

    private var supportingQuotes: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(status == .unticked ? "Check against your sources"
                 : status == .needsCorrection ? "What your sources say instead" : "What your sources say")
                .font(LexFont.meta)
                .foregroundStyle(Color.lexTextSecondary)
            ForEach(distinctCitations, id: \.self) { citation in
                FreeTextQuoteWithSource(citation: citation, source: sources[citation.source],
                                        onOpen: { onOpenCitation(citation) })
            }
        }
    }

    // MARK: - Helpers

    /// One entry per distinct source + locator + quote, in rubric order.
    private var distinctCitations: [Citation] {
        var seen = Set<String>()
        return citations.filter { seen.insert("\($0.source)|\($0.locator)|\($0.anchor)").inserted }
    }

    private func chipButton(_ citation: Citation) -> some View {
        let source = sources[citation.source]
        return Button { onOpenCitation(citation) } label: {
            CitationChip(sourceLabel: source?.shortName ?? citation.source, locator: citation.locator,
                         isOwnNotes: source?.type == .ownNotes, showsDisclosure: true)
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens the full citation")
    }
}
