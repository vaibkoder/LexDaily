import SwiftUI

// D1 — the chunky Duolingo-style button (design-tokens.md "Borders & the chunky 3D
// pattern"): a flat colour fill with a hard, blur-free drop shadow directly under it in the
// tint's `-d` shade. Pressed = the shape moves down by the shadow's offset and the shadow
// collapses, so it looks like it depresses into itself.

struct ChunkyButtonStyle: ButtonStyle {
    enum Tint {
        case green, blue, orange, red, ghost, disabled
        /// White button sitting on a solid green hero (B1's "Start", the prototype's `.today .b`).
        case onGreen

        var fill: Color {
            switch self {
            case .green: return .lexGreen
            case .blue: return .lexBlue
            case .orange: return .lexOrange
            case .red: return .lexRed
            case .ghost: return .lexSurface
            case .disabled: return .lexSurface2
            case .onGreen: return .lexBackground
            }
        }

        var shadow: Color {
            switch self {
            case .green: return .lexGreenDark
            case .blue: return .lexBlueDark
            case .orange: return .lexOrangeDark
            case .red: return .lexRedDark
            case .onGreen: return .lexGreenDark
            case .ghost, .disabled: return .lexLine
            }
        }

        var label: Color {
            switch self {
            case .ghost: return .lexBlueText
            case .disabled: return .lexTextTertiary
            case .onGreen: return .lexGreenText
            default: return .lexOnColor
            }
        }

        var border: Color? {
            switch self {
            case .ghost, .disabled: return .lexLine
            default: return nil
            }
        }
    }

    enum Size {
        case regular, small

        var radius: CGFloat { self == .regular ? LexRadius.md : LexRadius.sm }
        var offset: CGFloat { self == .regular ? LexChunkyOffset.button : 3 }
        var padding: EdgeInsets {
            self == .regular
                ? EdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14)
                : EdgeInsets(top: 9, leading: 10, bottom: 9, trailing: 10)
        }
        var font: Font { self == .regular ? LexFont.button : LexFont.buttonSmall }
    }

    var tint: Tint = .green
    var size: Size = .regular

    func makeBody(configuration: Configuration) -> some View {
        let isPressed = configuration.isPressed && tint != .disabled
        return configuration.label
            .font(size.font)
            .lexButtonLabelStyle()
            .foregroundStyle(tint.label)
            .padding(size.padding)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: size.radius, style: .continuous)
                    .fill(tint.fill)
                    .overlay(
                        RoundedRectangle(cornerRadius: size.radius, style: .continuous)
                            .strokeBorder(tint.border ?? .clear, lineWidth: LexBorder.standard)
                    )
            )
            .offset(y: isPressed ? size.offset : 0)
            .background(
                RoundedRectangle(cornerRadius: size.radius, style: .continuous)
                    .fill(tint.shadow)
                    .offset(y: isPressed ? 0 : size.offset)
            )
            .padding(.bottom, size.offset)
            .animation(.easeOut(duration: 0.08), value: configuration.isPressed)
            // A light tap as the button goes down (Q1 "feel"); none for the disabled variant.
            .sensoryFeedback(.impact(weight: .light), trigger: configuration.isPressed) { _, pressed in
                pressed && tint != .disabled
            }
            .allowsHitTesting(tint != .disabled)
    }
}

extension ButtonStyle where Self == ChunkyButtonStyle {
    static func chunky(_ tint: ChunkyButtonStyle.Tint = .green, size: ChunkyButtonStyle.Size = .regular) -> ChunkyButtonStyle {
        ChunkyButtonStyle(tint: tint, size: size)
    }
}
