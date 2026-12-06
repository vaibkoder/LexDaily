import SwiftUI

// D1 — the fixed 5-item tab bar (screens.md "TabBar"): Learn/Knowhow/Debrief/Quests/Me, one
// active. Signature frozen by architecture §5.6 (`LexTabBar(selection: Binding<LexTab>)`).
struct LexTabBar: View {
    @Binding var selection: LexTab

    private func icon(for tab: LexTab) -> String {
        switch tab {
        case .learn: return "house.fill"
        case .knowhow: return "note.text"
        case .debrief: return "mic.fill"
        case .quests: return "shippingbox.fill"
        case .me: return "person.fill"
        }
    }

    private func label(for tab: LexTab) -> String {
        switch tab {
        case .learn: return "Learn"
        case .knowhow: return "Knowhow"
        case .debrief: return "Debrief"
        case .quests: return "Quests"
        case .me: return "Me"
        }
    }

    var body: some View {
        HStack(spacing: 6) {
            ForEach(LexTab.allCases, id: \.self) { tab in
                let isOn = selection == tab
                Button {
                    selection = tab
                } label: {
                    VStack(spacing: 2) {
                        Image(systemName: icon(for: tab))
                            .font(.system(size: 19, weight: .bold))
                            .frame(height: 24)   // same box for every glyph, so the labels line up
                        Text(label(for: tab))
                            .font(.system(.caption2, design: .rounded, weight: .heavy))
                    }
                    // Like the system tab bar: labels stop growing at the default size (five must fit
                    // across a small phone) and a long press shows them large (Large Content Viewer).
                    .dynamicTypeSize(...DynamicTypeSize.large)
                    .foregroundStyle(isOn ? Color.lexBlueText : Color.lexTextTertiary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
                    .background(isOn ? Color.lexBlueLight : Color.clear)
                    .overlay(
                        RoundedRectangle(cornerRadius: LexRadius.sm, style: .continuous)
                            .strokeBorder(isOn ? Color.lexBlue : Color.clear, lineWidth: LexBorder.standard)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: LexRadius.sm, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(label(for: tab))
                .accessibilityShowsLargeContentViewer {
                    Label(label(for: tab), systemImage: icon(for: tab))
                }
                .accessibilityAddTraits(isOn ? [.isSelected] : [])
            }
        }
        // Side insets clear the display's rounded corners, so the edge tabs' highlight box isn't
        // clipped (the Me tab's right edge was); the bottom safe area already clears the home indicator.
        .padding(EdgeInsets(top: 6, leading: 14, bottom: 4, trailing: 14))
        .background(Color.lexBackground)
        .overlay(alignment: .top) {
            Rectangle().fill(Color.lexLine).frame(height: LexBorder.standard)
        }
    }
}

#Preview {
    @Previewable @State var tab = LexTab.learn
    return LexTabBar(selection: $tab)
}
