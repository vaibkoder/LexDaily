import SwiftUI

// D1 — the 4-up FSRS rating row (screens.md "RateButtons (FSRS)"): Again/Hard/Good/Easy,
// one highlighted as the suggested choice, with interval sub-labels.

struct RateButtons: View {
    struct Rating: Identifiable {
        var id: String { label }
        var label: String
        var interval: String
        var tint: ChunkyButtonStyle.Tint
    }

    static let defaultRatings: [Rating] = [
        Rating(label: "Again", interval: "<10m", tint: .red),
        Rating(label: "Hard", interval: "1d", tint: .orange),
        Rating(label: "Good", interval: "3d", tint: .green),
        Rating(label: "Easy", interval: "7d", tint: .blue),
    ]

    var ratings: [Rating] = defaultRatings
    var suggested: String = "Good"
    var onRate: (String) -> Void

    var body: some View {
        HStack(spacing: 8) {
            ForEach(ratings) { rating in
                VStack(spacing: 4) {
                    Button(rating.label) { onRate(rating.label) }
                        .buttonStyle(.chunky(rating.tint, size: .small))
                    Text(rating.interval)
                        .font(.system(size: 9, weight: .heavy, design: .rounded))
                        .foregroundStyle(Color.lexTextTertiary)
                }
                .opacity(rating.label == suggested ? 1 : 0.85)
                .scaleEffect(rating.label == suggested ? 1.06 : 1)
            }
        }
    }
}

#Preview {
    RateButtons(onRate: { _ in })
        .padding()
}
