import SwiftUI
import LexCore

/// The B1 node-tap sheet ("B1:node"): the topic's freshness and "Practise this topic" (≤ 5 items,
/// `SessionMode.daily`).
struct LearnTopicSheet: View {
    let node: PathNode
    var onPractice: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(node.topic).font(LexFont.heading).foregroundStyle(Color.lexText)
            HStack(spacing: 8) {
                Badge(stateLabel, tint: stateTint, tintLight: stateTintLight)
                if let freshness = node.freshness {
                    Text("\(Int((freshness * 100).rounded()))% fresh")
                        .font(LexFont.meta)
                        .foregroundStyle(Color.lexTextTertiary)
                }
            }
            Text("\(node.conceptIds.count) concept\(node.conceptIds.count == 1 ? "" : "s") in this topic.")
                .font(LexFont.body)
                .foregroundStyle(Color.lexTextSecondary)
            Spacer(minLength: 0)
            if node.state == .paused {
                Text("Paused: its source is superseded or out of date. Check currency before relying on it.")
                    .font(LexFont.meta).foregroundStyle(Color.lexRedText)
            }
            Button("Practise this topic", action: onPractice)
                .buttonStyle(.chunky(node.state == .paused ? .disabled : .blue))
                .disabled(node.state == .paused)
        }
        .padding(LexSpacing.gutter)
        .presentationDetents([.medium])
        .presentationBackground(Color.lexBackground)
        .onAppear { ScreenReady.log(["B1"]) }
    }

    private var stateLabel: String {
        switch node.state {
        case .new: return "New"
        case .fresh: return "Fresh"
        case .fading: return "Fading"
        case .rusty: return "Needs a refresh"
        case .paused: return "Paused"
        }
    }

    private var stateTint: Color {
        switch node.state {
        case .fresh: return .lexGreenText
        case .fading: return .lexGoldText
        case .rusty, .paused: return .lexRedText
        case .new: return .lexBlueText
        }
    }

    private var stateTintLight: Color {
        switch node.state {
        case .fresh: return .lexGreenLight
        case .fading: return .lexGoldLight
        case .rusty, .paused: return .lexRedLight
        case .new: return .lexBlueLight
        }
    }
}
