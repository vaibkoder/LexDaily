import SwiftUI
import LexCore

// RD3 — currency on the review, always visible (invariant 2): the question's currency status in words +
// icon and its note, then each cited source's as-at date with any currency warning or supersession.

struct FreeTextCurrencyNote: View {
    var question: Question
    var sources: [String: Source]

    /// Cited sources in first-citation order, one entry each.
    private var citedSources: [(id: String, source: Source?)] {
        var seen = Set<String>()
        return question.citations.map(\.source).filter { seen.insert($0).inserted }.map { ($0, sources[$0]) }
    }

    private var hasSourceWarning: Bool {
        citedSources.contains { $0.source?.currencyWarning?.isEmpty == false || $0.source?.supersededBy != nil }
    }

    private var needsCheck: Bool { question.currency.status != .current || hasSourceWarning }

    private var statusWords: String {
        switch question.currency.status {
        case .stale: return "Out of date — don't rely on this answer as current law"
        case .check: return "Check currency before relying on this"
        case .current: return hasSourceWarning ? "Check currency — a cited source carries a warning"
                                               : "Current as at your sources' dates"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label {
                Text(statusWords).font(LexFont.label).fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: needsCheck ? "exclamationmark.triangle.fill" : "calendar.badge.checkmark")
            }
            .foregroundStyle(needsCheck ? Color.lexGoldText : Color.lexText)

            if !question.currency.note.isEmpty {
                Text(question.currency.note)
                    .lexReadingStyle()
                    .foregroundStyle(Color.lexText)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(alignment: .leading, spacing: 8) {
                ForEach(citedSources, id: \.id) { entry in
                    sourceLine(entry.id, entry.source)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.lexSurface2, in: RoundedRectangle(cornerRadius: LexRadius.md, style: .continuous))
        .overlay {
            if needsCheck {
                RoundedRectangle(cornerRadius: LexRadius.md, style: .continuous)
                    .strokeBorder(Color.lexGold, lineWidth: 1)
            }
        }
    }

    private func sourceLine(_ id: String, _ source: Source?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(sourceHeadline(id, source))
                .font(LexFont.metaReading)
                .foregroundStyle(Color.lexTextSecondary)
                .fixedSize(horizontal: false, vertical: true)
            if let next = source?.supersededBy {
                warning("Superseded by \(sources[next]?.shortName ?? next).")
            }
            if let text = source?.currencyWarning, !text.isEmpty {
                warning(text)
            }
        }
    }

    private func sourceHeadline(_ id: String, _ source: Source?) -> String {
        guard let source else { return "\(id) — not in your library" }
        let kind = source.type == .ownNotes ? "your knowhow, " : ""
        return "\(source.shortName) — \(kind)\(source.jurisdiction), as at "
            + source.asAt.formatted(date: .abbreviated, time: .omitted)
    }

    private func warning(_ text: String) -> some View {
        Label {
            Text(text).lexReadingStyle(LexFont.metaReading).fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: "exclamationmark.triangle")
        }
        .foregroundStyle(Color.lexGoldText)
    }
}
