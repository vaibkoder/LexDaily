import SwiftUI
import LexCore

// RD3 — the top of the B5–B7 review: the result in words + an icon ("3 of 5 key points covered") and a
// short tone word, on a neutral surface. The tone colour appears only on the icon and a thin accent bar.

struct FreeTextResultSummary: View {
    var hits: Int
    var total: Int
    var isSelfGraded: Bool
    /// Points stated differently from the sources (never counted as covered).
    var corrections: Int = 0
    /// The learner changed at least one AI verdict ("I covered this" / "Mark as missing").
    var overridden: Bool = false

    private var tone: FeedbackSheet.Tone { FreeTextGrading.tone(hits: hits, total: total) }
    private var accent: Color { isSelfGraded ? .lexTextTertiary : tone.accent }

    private var title: String {
        isSelfGraded ? "Self-graded: \(hits) of \(total) ticked" : "\(hits) of \(total) key points covered"
    }

    private var subtitle: String {
        isSelfGraded
            ? "No AI check this time. Tick each point you covered."
            : [FreeTextGrading.toneWord(hits: hits, total: total),
               corrections > 0 ? "\(corrections) need\(corrections == 1 ? "s" : "") correction" : nil,
               overridden ? "includes your changes to the AI check" : "checked against your sources"]
                .compactMap { $0 }.joined(separator: " · ")
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                Circle().fill(accent)
                Image(systemName: isSelfGraded ? "person.fill" : tone.icon)
                    .font(LexFont.meta)
                    .foregroundStyle(Color.lexOnColor)
            }
            .frame(width: 30, height: 30)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(LexFont.subheading)
                    .foregroundStyle(Color.lexText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text(subtitle)
                    .font(LexFont.metaReading)
                    .foregroundStyle(Color.lexTextSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(EdgeInsets(top: 14, leading: 18, bottom: 14, trailing: 14))
        .background(Color.lexSurface2, in: RoundedRectangle(cornerRadius: LexRadius.md, style: .continuous))
        .overlay(alignment: .leading) {
            UnevenRoundedRectangle(topLeadingRadius: LexRadius.md, bottomLeadingRadius: LexRadius.md,
                                   style: .continuous)
                .fill(accent)
                .frame(width: 5)
        }
        .accessibilityElement(children: .combine)
    }
}
