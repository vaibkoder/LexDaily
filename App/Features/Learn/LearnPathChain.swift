import SwiftUI
import LexCore

/// B1's Duolingo-style path for one unit: a vertical chain of `PathNodeView`s offset left/right in a
/// gentle sine, a "REFRESH" bubble over the current node, and Lex peeking beside the chain. Offsets
/// never push a node or its label past the column, so nothing clips horizontally.
struct LearnPathChain: View {
    let nodes: [PathNode]
    let tint: Color
    let shadow: Color
    let tintText: Color
    var showsMascot: Bool = false
    var onTapNode: (PathNode) -> Void

    /// Peak sideways swing of the chain (the prototype's `--x` runs 0 → 60 → -44).
    private let amplitude: CGFloat = 58

    var body: some View {
        VStack(spacing: 18) {
            ForEach(Array(nodes.enumerated()), id: \.element.learnChainId) { index, node in
                nodeWrapper(node)
                    .offset(x: xOffset(index))
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 14)
        .padding(.bottom, 6)
        .overlay(alignment: .topLeading) {
            if showsMascot, nodes.count >= 3 {
                LexMascot(pose: .think, size: 56)
                    .padding(.top, 96)
                    .padding(.leading, 6)
                    .accessibilityHidden(true)   // decorative here; the nodes carry the meaning
            }
        }
    }

    private func nodeWrapper(_ node: PathNode) -> some View {
        VStack(spacing: 8) {
            if node.isCurrent {
                LearnRefreshBubble(textColor: tintText)
            }
            Button { onTapNode(node) } label: {
                PathNodeView(state: Self.viewState(for: node), domainColor: tint, domainShadow: shadow,
                             label: Self.label(for: node.topic, among: nodes), accessibilityName: node.topic)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens this topic")
        }
    }

    /// A gentle sine: 0, right, right, centre, left, left, … (period ≈ 7 nodes).
    private func xOffset(_ index: Int) -> CGFloat {
        amplitude * CGFloat(sin(Double(index) * 0.9))
    }

    /// Topics read "Consent · withdrawal clause in consumer terms". A node shows the head ("Consent")
    /// when it's unique in the unit, else the tail, so neighbouring nodes don't all read "Trade marks".
    static func label(for topic: String, among nodes: [PathNode]) -> String {
        let parts = topic.components(separatedBy: " · ")
        guard let head = parts.first, parts.count > 1 else { return topic }
        let sharesHead = nodes.filter { $0.topic.hasPrefix(head + " · ") }.count > 1
        guard sharesHead else { return head }
        let tail = parts.dropFirst().joined(separator: " · ")
        return tail.prefix(1).uppercased() + tail.dropFirst()
    }

    static func viewState(for node: PathNode) -> PathNodeView.State {
        if node.state == .paused { return .paused }   // never dressed up as "today's refresh"
        if node.isCurrent { return .current }
        switch node.state {
        case .new: return .new
        case .fresh: return .fresh
        case .fading: return .fading
        case .rusty: return .rusty
        case .paused: return .paused
        }
    }
}

/// The `.bub` callout over the current node: "REFRESH" with a downward tail.
private struct LearnRefreshBubble: View {
    let textColor: Color

    var body: some View {
        Text("REFRESH")
            .font(LexFont.buttonSmall)
            .tracking(0.7)
            .foregroundStyle(textColor)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color.lexSurface)
                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(Color.lexLine, lineWidth: LexBorder.standard))
            )
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(Color.lexSurface)
                    .frame(width: 10, height: 10)
                    .overlay(alignment: .bottomTrailing) {
                        // Only the two outer edges of the rotated square are bordered.
                        Path { p in
                            p.move(to: CGPoint(x: 10, y: 0))
                            p.addLine(to: CGPoint(x: 10, y: 10))
                            p.addLine(to: CGPoint(x: 0, y: 10))
                        }
                        .stroke(Color.lexLine, lineWidth: LexBorder.standard)
                    }
                    .rotationEffect(.degrees(45))
                    .offset(y: 5)
            }
            .accessibilityHidden(true)
    }
}

private extension PathNode {
    /// Topics can repeat across domains (the "Your notes" chain merges several), so key by both.
    var learnChainId: String { domain + "\u{1F}" + topic }
}
