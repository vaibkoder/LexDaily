import SwiftUI

// D1 — the rubric checklist shown after grading (screens.md "KeyPointList / RubricRow"):
// neutral/unrevealed, hit (green check) or miss (red x); each row can carry citation chips.

struct RubricRow: View {
    enum State { case neutral, hit, miss }

    var text: String
    var state: State = .neutral
    var citations: [(source: String, locator: String)] = []

    private var iconColor: Color {
        switch state {
        case .neutral: return .lexTextTertiary
        case .hit: return .lexGreen
        case .miss: return .lexRed
        }
    }

    private var icon: String {
        switch state {
        case .neutral: return "circle"
        case .hit: return "checkmark.circle.fill"
        case .miss: return "xmark.circle.fill"
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(iconColor)
            VStack(alignment: .leading, spacing: 6) {
                Text(text)
                    .font(LexFont.body)
                    .foregroundStyle(Color.lexText)
                if !citations.isEmpty {
                    LexFlowLayout {
                        ForEach(Array(citations.enumerated()), id: \.offset) { _, c in
                            CitationChip(sourceLabel: c.source, locator: c.locator)
                        }
                    }
                }
            }
        }
    }
}

struct KeyPointList: View {
    var rows: [RubricRow]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in row }
        }
    }
}

#Preview {
    KeyPointList(rows: [
        RubricRow(text: "Identifies the consent exception", state: .hit, citations: [(source: "PDPA", locator: "s 13")]),
        RubricRow(text: "Notes the notification duty", state: .miss),
        RubricRow(text: "Cites the relevant timeline", state: .neutral),
    ])
    .padding()
}
