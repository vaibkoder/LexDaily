import SwiftUI
import LexCore

// RD3 — the main takeaway under the result: the first missing key point (its rubric text) with the source
// line that supports it; when every point is covered (or when self-grading), the question's
// `whyItMatters`. Never the grader's free-text feedback (invariant 1).

struct FreeTextTakeaway: View {
    var question: Question
    var hits: Set<Int>
    var corrections: [Int: String] = [:]
    var isSelfGraded: Bool
    var sources: [String: Source]
    var onOpenCitation: (Citation) -> Void

    /// A point stated differently outranks a point left out: getting it wrong is the costlier habit.
    private var firstMissing: (point: RubricPoint, citation: Citation?, wrote: String?)? {
        guard !isSelfGraded else { return nil }
        let open = question.rubric.indices.filter { !hits.contains($0) }
        guard let index = open.first(where: { corrections[$0] != nil }) ?? open.first else { return nil }
        let point = question.rubric[index]
        let citation = point.cites.lazy.compactMap { id in question.citations.first { $0.id == id } }.first
        return (point, citation, corrections[index])
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let missing = firstMissing {
                eyebrow("Main takeaway")
                Text("\(Text(missing.wrote == nil ? "You missed:" : "Needs correction:").fontWeight(.semibold)) \(missing.point.point)")
                    .lexReadingStyle()
                    .foregroundStyle(Color.lexText)
                    .fixedSize(horizontal: false, vertical: true)
                if let wrote = missing.wrote {
                    Text("You wrote “\(wrote)”.")
                        .lexReadingStyle(LexFont.metaReading)
                        .italic()
                        .foregroundStyle(Color.lexTextSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let citation = missing.citation {
                    FreeTextQuoteWithSource(citation: citation, source: sources[citation.source],
                                            onOpen: { onOpenCitation(citation) })
                }
            } else if !question.whyItMatters.isEmpty {
                eyebrow("Why it matters")
                Text(question.whyItMatters)
                    .lexReadingStyle()
                    .foregroundStyle(Color.lexText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func eyebrow(_ text: String) -> some View {
        Text(text).font(LexFont.eyebrow).lexEyebrowStyle().foregroundStyle(Color.lexTextSecondary)
            .accessibilityAddTraits(.isHeader)
    }
}
