import SwiftUI

// D1 — a small "source · locator" chip (screens.md "CitationChip"): neutral, or
// highlighted (`.hlc`) when it's the passage quoted directly in a feedback sheet. Every
// grounded claim in the app is expected to carry at least one of these — the grounding
// invariant made visible.
//
// RD3 (additive): `isOwnNotes` marks the user's own knowhow (`SourceType.ownNotes`) so it never
// looks like a statute chip — a note icon, a dashed outline instead of a fill, and a spoken
// "your knowhow" label. `showsDisclosure` adds a trailing chevron when the chip opens a detail sheet.

struct CitationChip: View {
    var sourceLabel: String
    var locator: String
    var isHighlighted: Bool = false
    var isOwnNotes: Bool = false
    var showsDisclosure: Bool = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            if isOwnNotes {
                Image(systemName: "note.text")
                    .accessibilityHidden(true)
            }
            Text("\(sourceLabel) · \(locator)")
                .fixedSize(horizontal: false, vertical: true)
            if showsDisclosure {
                Image(systemName: "chevron.right")
                    .imageScale(.small)
                    .accessibilityHidden(true)
            }
        }
        .font(LexFont.meta)
        .foregroundStyle(foreground)
        .padding(EdgeInsets(top: 5, leading: 7, bottom: 5, trailing: 7))
        .background(background)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(isOwnNotes ? "Your knowhow, \(sourceLabel), \(locator)" : "\(sourceLabel), \(locator)")
    }

    private var foreground: Color {
        if isHighlighted { return .lexHighlightText }
        return isOwnNotes ? .lexPurpleText : .lexTextSecondary
    }

    @ViewBuilder private var background: some View {
        let shape = RoundedRectangle(cornerRadius: LexRadius.xs - 1, style: .continuous)
        if isHighlighted {
            shape.fill(Color.lexHighlight)
        } else if isOwnNotes {
            shape.fill(Color.lexSurface)
                .overlay(shape.strokeBorder(Color.lexPurple.opacity(0.6),
                                            style: StrokeStyle(lineWidth: 1, dash: [3, 2])))
        } else {
            shape.fill(Color.lexSurface2)
        }
    }
}

#Preview {
    VStack(alignment: .leading, spacing: 6) {
        CitationChip(sourceLabel: "PDPA", locator: "s 24")
        CitationChip(sourceLabel: "PDPA", locator: "s 24", isHighlighted: true)
        CitationChip(sourceLabel: "PDPA Knowhow (own)", locator: "S124 / M56", isOwnNotes: true, showsDisclosure: true)
    }
    .padding()
}
