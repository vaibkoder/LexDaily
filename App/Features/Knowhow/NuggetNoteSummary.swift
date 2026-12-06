import SwiftUI
import LexCore

/// C3's header: the whole note in the user's own (anonymised) words, labelled as their own note —
/// never as authority — with any limits they recorded kept in view.
struct NuggetNoteSummary: View {
    let nugget: Nugget
    let tags: [String]

    var body: some View {
        Card(chunky: true) {
            VStack(alignment: .leading, spacing: LexSpacing.md) {
                // A wrapping label, not a (fixed-size) Badge: "not legal authority" must never be cut off.
                Label("Your practice note \u{00B7} not legal authority", systemImage: "person.crop.circle")
                    .font(LexFont.meta)
                    .foregroundStyle(Color.lexTextSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(NuggetDisplay.mainText(of: nugget))
                    .lexReadingStyle(LexFont.prompt)
                    .foregroundStyle(Color.lexText)
                    .fixedSize(horizontal: false, vertical: true)
                if !nugget.whatWorked.isEmpty { detail("Context", nugget.whatHappened) }
                detail("When this might not apply", nugget.caveats)
                detail("Exact wording", nugget.wording, font: LexFont.doc)
                detail("Source", nugget.sourceNote)
                if !tags.isEmpty {
                    LexFlowLayout { ForEach(tags, id: \.self) { Pill($0) } }
                }
                Text("Saved \(NuggetDisplay.dayLabel(nugget.createdAt))")
                    .font(LexFont.meta).foregroundStyle(Color.lexTextTertiary)
            }
        }
    }

    @ViewBuilder
    private func detail(_ label: String, _ value: String?, font: Font = LexFont.reading) -> some View {
        if let value = value?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty {
            VStack(alignment: .leading, spacing: 2) {
                Text(label).font(LexFont.meta).foregroundStyle(Color.lexTextSecondary)
                Text(value).lexReadingStyle(font).foregroundStyle(Color.lexText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
        }
    }
}
