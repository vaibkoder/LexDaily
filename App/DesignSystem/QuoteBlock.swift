import SwiftUI

// D1 — a serif source quote (screens.md "QuoteBlock"), optionally with a highlighted span
// marking the matched/grounding passage.

struct QuoteBlock: View {
    var text: String
    /// A substring of `text` to render with the highlight background; nil highlights nothing.
    var highlighted: String?

    var body: some View {
        Text(attributed)
            .font(LexFont.doc)
            .foregroundStyle(Color.lexTextSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var attributed: AttributedString {
        var s = AttributedString(text)
        if let highlighted, let range = s.range(of: highlighted) {
            s[range].backgroundColor = .lexHighlight
            s[range].foregroundColor = .lexHighlightText
        }
        return s
    }
}

#Preview {
    QuoteBlock(
        text: "An organisation must not transfer personal data outside Singapore unless it takes steps to ensure comparable protection.",
        highlighted: "comparable protection"
    )
    .padding()
}
