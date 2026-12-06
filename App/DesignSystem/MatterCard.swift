import SwiftUI

// D1 — a matter debrief list row (screens.md "MatterCard"): codename, tag chips, last-debrief
// meta, trailing MicButton. Matters are codenames only (README invariant 5) — this view
// only ever receives the codename, never a real client name.

struct MatterCard: View {
    var codename: String
    var tags: [String]
    var lastDebriefMeta: String
    var onMic: () -> Void

    var body: some View {
        Card(chunky: true) {
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(codename).font(LexFont.body).foregroundStyle(Color.lexText)
                    LexFlowLayout(spacing: 6) {
                        ForEach(tags, id: \.self) { Pill($0) }
                    }
                    Text(lastDebriefMeta).font(LexFont.meta).foregroundStyle(Color.lexTextTertiary)
                }
                Spacer(minLength: 0)
                MicButton(style: .small, action: onMic)
            }
        }
    }
}

#Preview {
    MatterCard(codename: "Project Falcon", tags: ["Contract", "Active"], lastDebriefMeta: "Last debrief 6 days ago", onMic: {})
        .padding()
}
