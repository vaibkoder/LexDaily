import SwiftUI
import LexCore

/// What `SessionRunnerView` shows the B8 screen from: freshness Δ, key-point % and time, folded live
/// during the session by `SessionEngine.process` (`SessionStats`).
struct SessionSummary: Equatable {
    var conceptsTouched: Int
    var freshnessDeltaPercent: Int
    var keyPointsPercent: Int
    var timeText: String
    var confidentlyWrongCount: Int
}

/// "Session complete!" (B8, architecture §5.6): confetti, Lex "wow", the 3-up `ScoreTile` row, and a
/// warning card when the session left a confidently-wrong answer for tomorrow.
struct SessionCompleteView: View {
    let summary: SessionSummary
    var onContinue: () -> Void

    var body: some View {
        ZStack {
            Color.lexBackground.ignoresSafeArea()
            ConfettiOverlay().ignoresSafeArea()
            VStack(spacing: 18) {
                Spacer(minLength: 8)
                LexMascot(pose: .wow, size: 110)
                Text("Session complete!").font(LexFont.hero).foregroundStyle(Color.lexText)
                Text(subhead).font(LexFont.body).foregroundStyle(Color.lexTextSecondary)
                HStack(spacing: 10) {
                    ScoreTile(value: freshnessText, label: "Freshness", tint: .lexGreen)
                    ScoreTile(value: "\(summary.keyPointsPercent)%", label: "Key points", tint: .lexBlue)
                    ScoreTile(value: summary.timeText, label: "Time", tint: .lexOrange)
                }
                if summary.confidentlyWrongCount > 0 {
                    Card {
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(Color.lexRedText)
                            Text(warningText).font(LexFont.body).foregroundStyle(Color.lexText)
                        }
                    }
                    .overlay(
                        RoundedRectangle(cornerRadius: LexRadius.lg, style: .continuous)
                            .strokeBorder(Color.lexRed, lineWidth: LexBorder.standard)
                    )
                }
                Spacer()
                Button("Continue", action: onContinue).buttonStyle(.chunky(.green))
            }
            .padding(LexSpacing.gutter)
        }
        .onAppear { ScreenReady.log(["B8"]) }
    }

    private var subhead: String {
        "\(summary.conceptsTouched) concept\(summary.conceptsTouched == 1 ? "" : "s") refreshed"
    }

    private var freshnessText: String {
        summary.freshnessDeltaPercent >= 0 ? "+\(summary.freshnessDeltaPercent)%" : "\(summary.freshnessDeltaPercent)%"
    }

    private var warningText: String {
        summary.confidentlyWrongCount == 1
            ? "1 confidently wrong answer comes back tomorrow"
            : "\(summary.confidentlyWrongCount) confidently wrong answers come back tomorrow"
    }
}
