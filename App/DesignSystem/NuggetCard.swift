import SwiftUI

// D1 — a knowhow nugget (screens.md "NuggetCard"): compact list-view (tags + meta), or an
// extraction-view with the source QuoteBlock, timestamp and Edit/Keep actions.

struct NuggetCard: View {
    var title: String
    var tags: [String]
    var meta: String
    /// Optional status line in words + icon (e.g. "2 practice Qs", "Preparing practice…").
    var status: String? = nil
    var statusIcon: String? = nil

    var body: some View {
        Card(chunky: true) {
            VStack(alignment: .leading, spacing: 8) {
                // The user's own words: the calm reading face, never truncated to a line limit.
                Text(title)
                    .lexReadingStyle(LexFont.prompt)
                    .foregroundStyle(Color.lexText)
                    .fixedSize(horizontal: false, vertical: true)
                if !tags.isEmpty {
                    LexFlowLayout {
                        ForEach(tags, id: \.self) { tag in
                            Pill(tag, isOn: false)
                        }
                    }
                }
                Text(meta).font(LexFont.meta).foregroundStyle(Color.lexTextTertiary)
                if let status {
                    Label {
                        Text(status).fixedSize(horizontal: false, vertical: true)
                    } icon: {
                        Image(systemName: statusIcon ?? "circle")
                    }
                    .font(LexFont.meta)
                    .foregroundStyle(Color.lexTextSecondary)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// The extraction-view variant, shown right after a debrief pulls a nugget from a transcript.
struct NuggetExtractionCard: View {
    var quote: String
    var timestamp: String
    var onEdit: () -> Void
    var onKeep: () -> Void

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                QuoteBlock(text: quote)
                Text(timestamp).font(LexFont.meta).foregroundStyle(Color.lexTextTertiary)
                HStack(spacing: 8) {
                    Button("Edit", action: onEdit).buttonStyle(.chunky(.ghost, size: .small))
                    Button("Keep", action: onKeep).buttonStyle(.chunky(.green, size: .small))
                }
            }
        }
    }
}

#Preview {
    VStack(spacing: 12) {
        NuggetCard(title: "Capping liability at 12 months' fees", tags: ["Contract", "Matter: Falcon"], meta: "Logged 2 days ago · 3 practice Qs")
        NuggetExtractionCard(quote: "\u{201c}We agreed to cap it at twelve months' fees, not the contract value.\u{201d}", timestamp: "04:12", onEdit: {}, onKeep: {})
    }
    .padding()
}
