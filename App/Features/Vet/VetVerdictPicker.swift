import SwiftUI
import LexCore

/// Approve / Needs tweak / Reject. Each choice is words + an icon; the selected one is filled, outlined and
/// carries a "Selected" check, so the state never depends on colour.
struct VetVerdictPicker: View {
    @Binding var verdict: VetVerdict?

    var body: some View {
        VStack(spacing: 8) {
            ForEach(VetVerdict.allCases, id: \.self) { option in
                let on = verdict == option
                Button { verdict = option } label: {
                    HStack(spacing: 10) {
                        Image(systemName: option.vetIcon).font(.system(size: 20, weight: .bold))
                        Text(option.label).font(LexFont.label)
                        Spacer(minLength: 0)
                        if on {
                            Label("Selected", systemImage: "checkmark").font(LexFont.meta)
                        }
                    }
                    .foregroundStyle(on ? option.vetTint : Color.lexText)
                    .padding(EdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(on ? option.vetTintLight : Color.lexSurface)
                    .overlay(
                        RoundedRectangle(cornerRadius: LexRadius.md, style: .continuous)
                            .strokeBorder(on ? option.vetAccent : Color.lexLine, lineWidth: on ? LexBorder.chunky : LexBorder.standard)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: LexRadius.md, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }
}
