import SwiftUI

/// F2's confidently-wrong callout: "sure" answers rated again (`ProgressMath.confidentlyWrong`),
/// with "Practise these" straight into a session (`SessionRunnerView`). With none, Lex says so.
struct MeConfidentlyWrongSection: View {
    var count: Int
    var onPractise: () -> Void

    var body: some View {
        if count == 0 {
            LexTalkRow(text: "Nothing you were sure about and missed. Keep calling your confidence honestly.",
                       pose: .wow)
        } else {
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 6) {
                        Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Color.lexRedText)
                            .accessibilityHidden(true)
                        Text("Confidently wrong").font(LexFont.heading).foregroundStyle(Color.lexText)
                    }
                    Text("\(count) question\(count == 1 ? "" : "s") you were sure about, and missed.")
                        .font(LexFont.body)
                        .foregroundStyle(Color.lexTextSecondary)
                    Button("Practise these", action: onPractise)
                        .buttonStyle(.chunky(.red, size: .small))
                }
            }
        }
    }
}
