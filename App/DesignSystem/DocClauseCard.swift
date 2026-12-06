import SwiftUI

// D1 — a clause reads like a bookmarked document excerpt (screens.md "DocClauseCard"): a
// thick left accent border, red for "clause under review", green for "wording that landed".

struct DocClauseCard: View {
    enum Accent { case red, green }

    var caption: String
    var text: String
    var accent: Accent

    private var accentColor: Color { accent == .red ? .lexRed : .lexGreen }
    private var accentText: Color { accent == .red ? .lexRedText : .lexGreenText }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(caption)
                .font(LexFont.eyebrow)
                .lexEyebrowStyle()
                .foregroundStyle(accentText)
            Text(text)
                .font(LexFont.doc)
                .foregroundStyle(Color.lexText)
        }
        .padding(EdgeInsets(top: 10, leading: 12, bottom: 10, trailing: 12))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.lexSurface)
        .overlay(
            UnevenRoundedRectangle(topLeadingRadius: 6, bottomLeadingRadius: 6, bottomTrailingRadius: 14, topTrailingRadius: 14)
                .strokeBorder(Color.lexLine, lineWidth: LexBorder.standard)
        )
        .overlay(alignment: .leading) {
            Rectangle().fill(accentColor).frame(width: 5)
        }
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 6, bottomLeadingRadius: 6, bottomTrailingRadius: 14, topTrailingRadius: 14))
    }
}

#Preview {
    VStack(spacing: 12) {
        DocClauseCard(caption: "Clause under review", text: "\u{201c}The Supplier's liability shall not exceed...\u{201d}", accent: .red)
        DocClauseCard(caption: "Wording that landed", text: "\u{201c}Each party's liability is capped at the fees paid...\u{201d}", accent: .green)
    }
    .padding()
}
