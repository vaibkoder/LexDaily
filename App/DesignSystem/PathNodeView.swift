import SwiftUI
import UIKit

// D1 — a node on the Learn path (screens.md "PathNode"). Renders a model type's *state*
// (plain enum here — LexCore's `NodeState` maps to it in `LearnUnitSection`), so it carries the
// `View` suffix per the parallel-work naming rule.

struct PathNodeView: View {
    enum State {
        /// Default/untouched — star icon.
        case fresh
        /// Mastered — gold fill, crown icon.
        case mastered
        /// Slipping (freshness 70–90%) — amber (gold token) fill, star icon; the crown stays mastered-only.
        case fading
        /// Rusty — cracked overlay over a faded fill, "Needs a refresh" label.
        case rusty
        /// Source stale or superseded — grey, pause icon; never served as current (invariant 2).
        case paused
        /// Today's node — ring focus outline, bolt icon, "Refresh" callout.
        case current
        /// Not yet practised — plus icon, "New" label.
        case new
    }

    var state: State
    /// Tints a fresh/current/new node by domain (design-tokens.md domain mapping); ignored for
    /// mastered (always gold), fading (always amber) and paused (always grey).
    var domainColor: Color = .lexBlue
    var domainShadow: Color = .lexBlueDark
    var label: String?
    var diameter: CGFloat = 60
    /// A second, coloured line under the label ("Needs a refresh", "New"); nil = the state's default.
    var sublabel: String? = nil
    /// VoiceOver name when the visible label is abbreviated (e.g. the full topic); nil = `label`.
    var accessibilityName: String? = nil

    private var fill: Color {
        switch state {
        case .fresh, .current, .new: return domainColor
        case .mastered: return .lexGold
        case .fading: return .lexGold
        case .rusty: return domainColor.lexMixed(with: .lexFaded, amount: 0.6)
        case .paused: return .lexFaded
        }
    }

    private var shadow: Color {
        switch state {
        case .fresh, .current, .new: return domainShadow
        case .mastered: return .lexGoldDark
        case .fading: return .lexGoldDark
        case .rusty: return domainShadow.lexMixed(with: .lexLine3D, amount: 0.6)
        case .paused: return .lexLine3D
        }
    }

    private var systemIcon: String {
        switch state {
        case .fresh, .rusty, .fading: return "star.fill"
        case .mastered: return "crown.fill"
        case .current: return "bolt.fill"
        case .new: return "plus"
        case .paused: return "pause.fill"
        }
    }

    private var defaultSublabel: String? {
        switch state {
        case .rusty: return "Needs a refresh"
        case .new: return "New"
        case .fading: return "Fading"
        case .paused: return "Paused · check currency"
        case .fresh, .mastered, .current: return nil
        }
    }

    private var sublabelColor: Color {
        switch state {
        case .rusty: return .lexOrangeText
        case .fading: return .lexGoldText
        case .paused: return .lexRedText
        default: return .lexTextTertiary
        }
    }

    var body: some View {
        VStack(spacing: 6) {
            ZStack {
                Circle()
                    .fill(fill)
                    .frame(width: diameter, height: diameter)
                Image(systemName: systemIcon)
                    .font(.system(size: diameter * 0.36, weight: .black))
                    .foregroundStyle(state == .paused ? Color.lexTextTertiary : Color.lexOnColor)
                if state == .rusty {
                    PathNodeCrack()
                        .stroke(Color.lexBackground.opacity(0.9),
                                style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                        .frame(width: diameter, height: diameter)
                }
            }
            .background(
                Circle()
                    .fill(shadow)
                    .frame(width: diameter, height: diameter)
                    .offset(y: LexChunkyOffset.circleLarge)
            )
            .background {
                if state == .current {
                    // `.node.cur::before`: a 5px ring hugging the node and its 3D shadow.
                    Ellipse()
                        .strokeBorder(Color.lexLine, lineWidth: 5)
                        .frame(width: diameter + 18, height: diameter + 24)
                        .offset(y: LexChunkyOffset.circleLarge / 2)
                }
            }
            .padding(.bottom, LexChunkyOffset.circleLarge)
            .padding(.vertical, state == .current ? 6 : 0)

            if label != nil || (sublabel ?? defaultSublabel) != nil {
                VStack(spacing: 1) {
                    if let label {
                        Text(label)
                            .font(LexFont.nodeLabel)
                            .foregroundStyle(Color.lexTextSecondary)   // wraps in full: no truncated topics
                    }
                    if let sub = sublabel ?? defaultSublabel {
                        Text(sub)
                            .font(LexFont.nodeSublabel)
                            .foregroundStyle(sublabelColor)
                    }
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: diameter + 60)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: String {
        let status: String
        switch state {
        case .fresh: status = "fresh"
        case .mastered: status = "mastered"
        case .fading: status = "fading"
        case .rusty: status = "needs a refresh"
        case .paused: status = "paused, check currency"
        case .current: status = "today's refresh"
        case .new: status = "new"
        }
        return [accessibilityName ?? label, status].compactMap { $0 }.joined(separator: ", ")
    }
}

/// The `.crack` overlay: a jagged fracture across the upper-right of a rusty node.
private struct PathNodeCrack: Shape {
    nonisolated func path(in rect: CGRect) -> Path {
        var p = Path()
        let w = rect.width, h = rect.height
        p.move(to: CGPoint(x: w * 0.62, y: h * 0.04))
        p.addLine(to: CGPoint(x: w * 0.55, y: h * 0.22))
        p.addLine(to: CGPoint(x: w * 0.68, y: h * 0.30))
        p.addLine(to: CGPoint(x: w * 0.60, y: h * 0.46))
        p.move(to: CGPoint(x: w * 0.68, y: h * 0.30))
        p.addLine(to: CGPoint(x: w * 0.88, y: h * 0.26))
        return p
    }
}

extension Color {
    /// A linear RGB blend, used for the "rusty" node's `color-mix(in oklab, …)` look —
    /// close enough for a faded/desaturated node fill without pulling in a colour-space lib.
    /// Resolved per trait collection, so it follows light/dark mode.
    func lexMixed(with other: Color, amount: Double) -> Color {
        let a = UIColor(self)
        let b = UIColor(other)
        let t = CGFloat(min(max(amount, 0), 1))
        return Color(uiColor: UIColor.lexMix(a, b, amount: t))
    }
}

#Preview {
    HStack(spacing: 24) {
        PathNodeView(state: .new, label: "Patents")
        PathNodeView(state: .fresh, label: "Contract")
        PathNodeView(state: .fading, label: "Consent")
        PathNodeView(state: .current, label: "Refresh")
        PathNodeView(state: .rusty, label: "Passing off")
        PathNodeView(state: .paused, label: "Copyright")
        PathNodeView(state: .mastered, label: "Mastered")
    }
    .padding()
}
