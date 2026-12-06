import SwiftUI
import LexCore

// RD3 — the full citation behind a `CitationChip`: the source's full title, type, jurisdiction, as-at
// date and currency in words, the locator, the verified anchor quote and — when the library stores it —
// the whole passage. Own notes are labelled as the user's knowhow, never as legal authority.
// The caller loads the passage (it knows the repositories); this view only renders.

/// What the library holds for the passage behind a citation.
enum CitationFullText: Equatable {
    case loading
    case text(String)
    /// Built-in (seed) sources ship without their text.
    case notStored
    /// A user source whose stored passages don't contain this quote.
    case unavailable
}

struct CitationDetailSheet: View {
    var source: Source?
    var citation: Citation
    var fullText: CitationFullText
    /// The superseding source's short name, when the caller can look it up (else its id is shown).
    var supersededByName: String? = nil
    var onDone: () -> Void

    private var isOwnNotes: Bool { source?.type == .ownNotes }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: LexSpacing.lg) {
                    header
                    if isOwnNotes { ownNotesNote }
                    facts
                    section("Quoted passage") {
                        QuoteBlock(text: citation.anchor, highlighted: citation.anchor)
                    }
                    section("Full text") { fullTextView }
                }
                .padding(LexSpacing.gutter)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(Color.lexBackground)
            .navigationTitle("Source")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done", action: onDone).font(LexFont.label)
                }
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(typeLabel)
                .font(LexFont.eyebrow)
                .lexEyebrowStyle()
                .foregroundStyle(isOwnNotes ? Color.lexPurpleText : Color.lexTextSecondary)
            Text(source?.title ?? citation.source)
                .font(LexFont.subheading)
                .foregroundStyle(Color.lexText)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
        }
    }

    private var typeLabel: String {
        guard let source else { return "Source not in your library" }
        return isOwnNotes ? "Your knowhow" : source.type.libraryLabel
    }

    private var ownNotesNote: some View {
        Label {
            Text("Your knowhow — personal note, not legal authority. Check it against the law before relying on it.")
                .lexReadingStyle(LexFont.metaReading)
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: "note.text")
        }
        .foregroundStyle(Color.lexPurpleText)
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.lexSurface, in: RoundedRectangle(cornerRadius: LexRadius.sm, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: LexRadius.sm, style: .continuous)
            .strokeBorder(Color.lexPurple.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
    }

    private var facts: some View {
        VStack(alignment: .leading, spacing: 10) {
            factRow("Locator", citation.locator)
            if let source {
                factRow("Jurisdiction", source.jurisdiction)
                factRow("As at", source.asAt.formatted(date: .long, time: .omitted))
            }
            currencyRow
        }
    }

    private func factRow(_ label: String, _ value: String) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                factLabel(label).frame(minWidth: 96, alignment: .leading)
                factValue(value)
            }
            VStack(alignment: .leading, spacing: 2) {
                factLabel(label)
                factValue(value)
            }
        }
    }

    private func factLabel(_ text: String) -> some View {
        Text(text).font(LexFont.meta).foregroundStyle(Color.lexTextSecondary)
    }

    private func factValue(_ text: String) -> some View {
        Text(text).font(LexFont.reading).foregroundStyle(Color.lexText)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// Currency in words + an icon, never colour alone (invariant 2: stale material is flagged).
    private var currencyRow: some View {
        let (icon, text) = currencyWords
        return VStack(alignment: .leading, spacing: 4) {
            factLabel("Currency")
            Label {
                Text(text).lexReadingStyle().fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: icon)
            }
            .foregroundStyle(Color.lexText)
        }
    }

    private var currencyWords: (icon: String, text: String) {
        guard let source else { return ("questionmark.circle", "Unknown — this source isn't in your library.") }
        if let next = source.supersededBy {
            return ("exclamationmark.triangle", "Superseded by \(supersededByName ?? next). Don't rely on this as current.")
        }
        if let warning = source.currencyWarning, !warning.isEmpty {
            return ("exclamationmark.triangle", "Check currency: \(warning)")
        }
        return ("checkmark.circle", "No currency warning recorded. Accurate only as at the date above.")
    }

    @ViewBuilder private var fullTextView: some View {
        switch fullText {
        case .loading:
            ProgressView()
        case .text(let text):
            Text(highlightedPassage(text))
                .font(LexFont.doc)
                .lineSpacing(4)
                .foregroundStyle(Color.lexText)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
        case .notStored:
            quiet("Full text isn't stored for built-in sources. The quote above was checked against your copy.")
        case .unavailable:
            quiet("The full passage isn't stored in your library for this reference.")
        }
    }

    private func quiet(_ text: String) -> some View {
        Text(text).lexReadingStyle(LexFont.metaReading).foregroundStyle(Color.lexTextSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func highlightedPassage(_ text: String) -> AttributedString {
        var s = AttributedString(text)
        if let range = s.range(of: citation.anchor, options: .caseInsensitive) {
            s[range].backgroundColor = .lexHighlight
            s[range].foregroundColor = .lexHighlightText
        }
        return s
    }

    private func section(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(LexFont.eyebrow).lexEyebrowStyle().foregroundStyle(Color.lexTextSecondary)
                .accessibilityAddTraits(.isHeader)
            content()
        }
    }
}

#Preview {
    CitationDetailSheet(
        source: Source(id: "kh", title: "My practice notes (example)",
                       shortName: "Notes (own)", type: .ownNotes, asAt: .now, addedAt: .now, isSeed: true),
        citation: Citation(id: "c9", source: "kh", locator: "N12",
                           anchor: "an example sentence quoted from your own practice note"),
        fullText: .notStored, onDone: {})
}
