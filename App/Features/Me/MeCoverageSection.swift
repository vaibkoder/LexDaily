import SwiftUI
import LexCore

/// F2's coverage rows: % of active concepts reviewed in the last 90 days per domain, with a
/// never-tested count (`ProgressMath.coverage`).
struct MeCoverageSection: View {
    var rows: [CoverageRow]

    var body: some View {
        VStack(alignment: .leading, spacing: LexSpacing.sm) {
            Text("Coverage").font(LexFont.heading).foregroundStyle(Color.lexText)
            if rows.isEmpty {
                Card { Text("Nothing tracked yet.").font(LexFont.body).foregroundStyle(Color.lexTextSecondary) }
            } else {
                Card {
                    VStack(spacing: 10) {
                        ForEach(Array(rows.enumerated()), id: \.offset) { index, cov in
                            if index > 0 { Rectangle().fill(Color.lexLine).frame(height: LexBorder.standard) }
                            rowView(cov)
                        }
                    }
                }
            }
        }
    }

    private func rowView(_ cov: CoverageRow) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(cov.domain).font(LexFont.body).foregroundStyle(Color.lexText)
                if cov.neverTested > 0 {
                    Text("\(cov.neverTested) never tested").font(LexFont.meta).foregroundStyle(Color.lexTextTertiary)
                }
            }
            Spacer()
            Text("\(Int((cov.reviewed90d * 100).rounded()))%")
                .font(LexFont.button)
                .foregroundStyle(Color.lexTextSecondary)
        }
    }
}
