import SwiftUI
import LexCore

/// The A2 practice-area tile grid (`Taxonomy.areas`), reused by Settings' practice-areas picker.
struct AreaTileGrid: View {
    @Binding var selected: Set<String>

    private let columns = [GridItem(.flexible()), GridItem(.flexible())]

    var body: some View {
        LazyVGrid(columns: columns, spacing: 8) {
            ForEach(Taxonomy.areas, id: \.key) { area in
                Button {
                    if selected.contains(area.key) { selected.remove(area.key) } else { selected.insert(area.key) }
                } label: {
                    LexTile(icon: area.icon, label: area.name, tint: Self.tint(area.color), isOn: selected.contains(area.key))
                }
                .buttonStyle(.plain)
            }
        }
    }

    /// `Area.color` is a design-token colour name (design-tokens.md), not a `Color`.
    private static func tint(_ name: String) -> Color {
        switch name {
        case "blue": return .lexBlue
        case "green": return .lexGreen
        case "orange": return .lexOrange
        case "purple": return .lexPurple
        case "red": return .lexRed
        case "gold": return .lexGold
        default: return .lexBlue
        }
    }
}
