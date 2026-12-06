import SwiftUI

// D1 — shows the confidentiality redaction pass at work (screens.md "RedactionDiff"): the
// struck-through original inline with the inserted placeholder. README invariant 3: the
// redaction/alias pass runs before anything is stored or sent to the AI — this view is how
// the user sees, and can verify, that it happened.

struct RedactionDiff: View {
    var original: String
    var placeholder: String

    var body: some View {
        (
            Text(original).strikethrough().foregroundColor(.lexTextTertiary)
            + Text(" ")
            + Text(placeholder).foregroundColor(.lexPurpleText).bold()
        )
        .font(LexFont.doc)
    }
}

#Preview {
    VStack(alignment: .leading, spacing: 8) {
        RedactionDiff(original: "Acme Holdings", placeholder: "[MATTER: Falcon]")
        RedactionDiff(original: "S1234567D", placeholder: "[NRIC]")
    }
    .padding()
}
