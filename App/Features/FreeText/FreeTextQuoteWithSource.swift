import SwiftUI
import LexCore

// RD3 — a source quote on the review, joined to its citation chip.

/// A verbatim source quote joined to the chip that opens its full citation, with a leading rule so the
/// quote reads as belonging to the point above it. Own notes are labelled as the user's knowhow.
struct FreeTextQuoteWithSource: View {
    var citation: Citation
    var source: Source?
    var onOpen: () -> Void

    private var isOwnNotes: Bool { source?.type == .ownNotes }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            QuoteBlock(text: citation.anchor)
                .lineSpacing(4)
            Button(action: onOpen) {
                CitationChip(sourceLabel: source?.shortName ?? citation.source, locator: citation.locator,
                             isOwnNotes: isOwnNotes, showsDisclosure: true)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens the full citation")
            if isOwnNotes {
                Label("Your knowhow — personal note, not legal authority", systemImage: "note.text")
                    .font(LexFont.metaReading)
                    .foregroundStyle(Color.lexPurpleText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.leading, 12)
        .overlay(alignment: .leading) {
            Rectangle()
                .fill(isOwnNotes ? Color.lexPurple.opacity(0.5) : Color.lexLine)
                .frame(width: 3)
        }
    }
}
