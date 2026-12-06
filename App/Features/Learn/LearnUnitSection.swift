import SwiftUI
import LexCore

/// One Learn-path unit (B1): the domain's solid `UnitHeaderBanner` (locked when it has no concepts yet,
/// per 00-master.md — tapping it opens the Library; with a currency chip when its sources need
/// checking) plus its zig-zag `LearnPathChain`. Long units show the first `collapsedLimit` topics and a
/// "Show all N topics" row.
struct LearnUnitSection: View {
    let area: Area
    let concepts: [Concept]
    let nodes: [PathNode]
    var unitNumber: Int? = nil
    /// "SOURCE AS AT 2014 · CHECK CURRENCY" when a source behind this unit is flagged or stale.
    var currencyNote: String? = nil
    var showsMascot: Bool = false
    var onLocked: () -> Void
    var onTapNode: (PathNode) -> Void

    @State private var expanded = false

    private let collapsedLimit = 8
    private var isLocked: Bool { nodes.isEmpty }
    private var tint: Color { Color.lexDomain(area.name) }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if isLocked {
                Button(action: onLocked) {
                    UnitHeaderBanner(title: area.name, subtitle: "", isLocked: true, style: .solid,
                                     eyebrow: eyebrow(detail: nil))
                }
                .buttonStyle(.plain)
                .accessibilityHint("Opens the Library")
            } else {
                UnitHeaderBanner(title: area.name, subtitle: "", tint: tint, style: .solid,
                                 eyebrow: eyebrow(detail: countLine), shadow: Color.lexDomainDark(area.name),
                                 warning: currencyNote)
                LearnPathChain(nodes: visibleNodes, tint: tint, shadow: Color.lexDomainDark(area.name),
                               tintText: Color.lexDomainText(area.name), showsMascot: showsMascot,
                               onTapNode: onTapNode)
                if nodes.count > collapsedLimit {
                    showAllRow
                }
            }
        }
        .onAppear {
            // `-screen B1:expanded` opens unit 1's full list (screenshots can't tap "Show all").
            if unitNumber == 1, LaunchArgs.isScreen("B1"), LaunchArgs.screen?.state == "expanded" { expanded = true }
        }
    }

    /// Collapsed: the first topics, plus today's "REFRESH" node when it sits further down the path, so
    /// the current node is always on screen.
    private var visibleNodes: [PathNode] {
        guard !expanded, nodes.count > collapsedLimit else { return nodes }
        if let current = nodes.firstIndex(where: \.isCurrent), current >= collapsedLimit - 1 {
            return Array(nodes.prefix(collapsedLimit - 1)) + [nodes[current]]
        }
        return Array(nodes.prefix(collapsedLimit))
    }

    private var showAllRow: some View {
        Button {
            withAnimation(.easeInOut(duration: 0.25)) { expanded.toggle() }
        } label: {
            HStack(spacing: 6) {
                Text(expanded ? "Show fewer" : "Show all \(nodes.count) topics")
                Image(systemName: expanded ? "chevron.up" : "chevron.down")
                    .font(.system(size: 11, weight: .black))
            }
        }
        .buttonStyle(.chunky(.ghost, size: .small))
        .padding(.top, 6)
    }

    private func eyebrow(detail: String?) -> String {
        let head = unitNumber.map { "Unit \($0) · " } ?? ""
        return head + (detail ?? area.name)
    }

    private var countLine: String {
        // "Your notes" passes no area concepts; count the nodes' concepts instead.
        let n = concepts.isEmpty ? nodes.reduce(0) { $0 + $1.conceptIds.count } : concepts.count
        return "\(n) concept\(n == 1 ? "" : "s") · \(freshCount) fresh"
    }

    private var freshCount: Int { nodes.filter { $0.state == .fresh }.count }
}
