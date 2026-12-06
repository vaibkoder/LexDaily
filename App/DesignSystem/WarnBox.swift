import SwiftUI

// D1 — a gold callout for staleness/to-check items (screens.md "WarnBox").

struct WarnBox: View {
    var text: String

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(Color.lexGoldText)
            Text(text)
                .font(LexFont.meta)
                .foregroundStyle(Color.lexGoldText)
        }
        .padding(EdgeInsets(top: 10, leading: 12, bottom: 10, trailing: 12))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.lexGoldLight)
        .clipShape(RoundedRectangle(cornerRadius: LexRadius.md, style: .continuous))
    }
}

#Preview {
    WarnBox(text: "This source is 12 years old. Questions from it will say \u{201c}check currency\u{201d}.")
        .padding()
}
