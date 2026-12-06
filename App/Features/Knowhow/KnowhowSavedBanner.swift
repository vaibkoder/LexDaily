import SwiftUI

/// C1's brief confirmation after a save that really reached disk ("Saved to Knowhow").
struct KnowhowSavedBanner: View {
    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text("Saved to Knowhow").font(LexFont.label).foregroundStyle(Color.lexGreenText)
                Text("Its practice-question status shows on the note below.")
                    .font(LexFont.metaReading)
                    .foregroundStyle(Color.lexTextSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } icon: {
            Image(systemName: "checkmark.circle.fill")
                .font(LexFont.label)
                .foregroundStyle(Color.lexGreenText)
        }
        .padding(LexSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.lexSurface)
        .overlay(alignment: .leading) {
            Rectangle().fill(Color.lexGreen).frame(width: 4)
        }
        .clipShape(RoundedRectangle(cornerRadius: LexRadius.md, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: LexRadius.md, style: .continuous)
                .strokeBorder(Color.lexLine, lineWidth: LexBorder.standard)
        )
        .accessibilityElement(children: .combine)
    }
}
