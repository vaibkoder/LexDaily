import SwiftUI
import LexCore

// L2b — E4's card content (screens.md "SwipeCardStack" item): domain/topic chips, the proposed
// statement, the anchor quote highlighted in its source passage, and a citation + currency footer.
struct ConceptTriageCard: View {
    let proposal: ConceptProposal
    let passage: Passage?
    let source: Source?

    var body: some View {
        VStack(alignment: .leading, spacing: LexSpacing.md) {
            HStack(spacing: 6) {
                Pill(proposal.concept.domain, isOn: true)
                Pill(proposal.concept.topic)
            }
            Text(proposal.concept.statement)
                .font(LexFont.prompt)
                .foregroundStyle(Color.lexText)
                .fixedSize(horizontal: false, vertical: true)

            if let passage {
                QuoteBlock(text: passage.text, highlighted: proposal.anchor)
            }

            HStack {
                CitationChip(sourceLabel: source?.shortName ?? "Source", locator: passage?.locator ?? "")
                Spacer()
                Badge.currency(source?.currencyWarning == nil ? .current : .check)
            }
        }
        .padding(LexSpacing.lg)
        .frame(width: 320, alignment: .topLeading)
    }
}

#Preview {
    let source = Source(id: "s", title: "Demo", shortName: "Demo precedent", type: .precedent, asAt: .now, addedAt: .now)
    let passage = Passage(id: "s#1", sourceId: "s", locator: "cl 1",
                          text: "The Supplier's total liability shall not exceed the fees paid in the prior 12 months.")
    let concept = Concept(id: "c1", statement: "Liability caps are usually pegged to fees paid in a prior period.",
                          domain: "Contract", topic: "Limitation of liability", status: .proposed)
    let proposal = ConceptProposal(concept: concept, anchor: "shall not exceed the fees paid", anchorPassageId: "s#1")
    return ConceptTriageCard(proposal: proposal, passage: passage, source: source)
        .padding()
}
