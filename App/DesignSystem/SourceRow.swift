import SwiftUI

// D1 — a library source list row (screens.md "SourceRow"): type tag, title, meta chips
// (jurisdiction, as-at date, question count), with or without a staleness Badge and a
// held-back sub-note (README invariant 2: stale material is flagged, never served as current).

struct SourceRow: View {
    var typeTag: String
    var title: String
    var jurisdiction: String
    var asAt: String
    var questionCount: Int
    var currency: Badge.Status = .current
    var heldBackNote: String?

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 6) {
                // Large text: the two tags stack instead of pushing past the card edge.
                ViewThatFits(in: .horizontal) {
                    HStack {
                        Badge(typeTag, tint: .lexTextSecondary, tintLight: .lexSurface2)
                        Spacer()
                        Badge.currency(currency)
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        Badge(typeTag, tint: .lexTextSecondary, tintLight: .lexSurface2)
                        Badge.currency(currency)
                    }
                }
                Text(title).font(LexFont.label).foregroundStyle(Color.lexText)
                LexFlowLayout(spacing: 6) {
                    CitationChip(sourceLabel: jurisdiction, locator: asAt)
                    Text("\(questionCount) questions").font(LexFont.meta).foregroundStyle(Color.lexTextTertiary)
                }
                if let heldBackNote {
                    Text(heldBackNote).font(LexFont.meta).foregroundStyle(Color.lexRedText)
                }
            }
        }
    }
}

#Preview {
    VStack(spacing: 10) {
        SourceRow(typeTag: "ACT", title: "Personal Data Protection Act 2012", jurisdiction: "Singapore", asAt: "2024-01", questionCount: 14)
        SourceRow(typeTag: "BOOK", title: "Example Textbook (2012 ed.)", jurisdiction: "Singapore", asAt: "2012-01", questionCount: 0, currency: .stale, heldBackNote: "Questions from it are held back until refreshed.")
    }
    .padding()
}
