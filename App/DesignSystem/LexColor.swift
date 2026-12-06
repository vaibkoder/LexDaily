import SwiftUI
import UIKit

// D1 — colour tokens ported from the design prototype's `:root` custom properties. Every colour used anywhere in
// `App/` must come from here — no literal colours in feature code.
//
// Each family is `<name>` (base) / `<name>Dark` (darker — 3D shadow + text-on-tint) /
// `<name>Light` (tint background) / `<name>Text` (text-on-tint). Dynamic colours switch
// between the light/dark hex pair via a `UIColor` trait-collection provider, matching the
// CSS's `@media (prefers-color-scheme: dark)` wiring — there is no other SwiftUI mechanism
// needed for this (design-tokens.md, "Notes").

extension UIColor {
    /// `0xRRGGBB` (+ optional alpha) — matches the tokens table's hex values.
    nonisolated convenience init(hex: UInt32, alpha: CGFloat = 1) {
        let r = CGFloat((hex >> 16) & 0xFF) / 255
        let g = CGFloat((hex >> 8) & 0xFF) / 255
        let b = CGFloat(hex & 0xFF) / 255
        self.init(red: r, green: g, blue: b, alpha: alpha)
    }
}

extension UIColor {
    /// The trait provider runs wherever SwiftUI resolves colours — including its async render thread
    /// during animations — so it must not inherit the app's default MainActor isolation.
    nonisolated static func lexDynamic(light: UInt32, dark: UInt32,
                                       lightAlpha: Double, darkAlpha: Double) -> UIColor {
        UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(hex: dark, alpha: darkAlpha)
                : UIColor(hex: light, alpha: lightAlpha)
        }
    }

    /// Linear RGB blend of two (possibly dynamic) colours, resolved per trait collection.
    nonisolated static func lexMix(_ a: UIColor, _ b: UIColor, amount t: CGFloat) -> UIColor {
        UIColor { traits in
            let ca = a.resolvedColor(with: traits), cb = b.resolvedColor(with: traits)
            var r1: CGFloat = 0, g1: CGFloat = 0, b1: CGFloat = 0, a1: CGFloat = 0
            var r2: CGFloat = 0, g2: CGFloat = 0, b2: CGFloat = 0, a2: CGFloat = 0
            ca.getRed(&r1, green: &g1, blue: &b1, alpha: &a1)
            cb.getRed(&r2, green: &g2, blue: &b2, alpha: &a2)
            return UIColor(red: r1 + (r2 - r1) * t, green: g1 + (g2 - g1) * t,
                           blue: b1 + (b2 - b1) * t, alpha: a1 + (a2 - a1) * t)
        }
    }
}

extension Color {
    /// A fixed (non-dynamic) hex colour — used for the otter mascot palette, which has no
    /// dark-mode override by design.
    init(hex: UInt32, alpha: Double = 1) {
        self.init(uiColor: UIColor(hex: hex, alpha: alpha))
    }

    /// A colour that swaps between a light and dark hex value with the current colour scheme.
    init(light: UInt32, dark: UInt32, lightAlpha: Double = 1, darkAlpha: Double = 1) {
        self.init(uiColor: UIColor.lexDynamic(light: light, dark: dark,
                                               lightAlpha: lightAlpha, darkAlpha: darkAlpha))
    }

    // MARK: Neutrals

    static let lexBoard = Color(light: 0xEEF1F6, dark: 0x0A0E16)
    static let lexBackground = Color(light: 0xFFFFFF, dark: 0x111722)
    static let lexSurface = Color(light: 0xFFFFFF, dark: 0x18202E)
    static let lexSurface2 = Color(light: 0xF3F5F9, dark: 0x1F2838)
    static let lexLine = Color(light: 0xE2E6EE, dark: 0x2C374A)
    static let lexLine3D = Color(light: 0xCDD3DE, dark: 0x222C3D)
    static let lexText = Color(light: 0x2A3040, dark: 0xEEF1F7)
    static let lexTextSecondary = Color(light: 0x5C6577, dark: 0xB3BBCA)
    static let lexTextTertiary = Color(light: 0x8A92A3, dark: 0x7E889B)
    /// Text/icon on a saturated colour fill (`--on-c`).
    static let lexOnColor = Color.white

    // MARK: Blue — brand, Learn, primary links

    static let lexBlue = Color(light: 0x2F6BFF, dark: 0x5287FF)
    static let lexBlueDark = Color(light: 0x1C4FD4, dark: 0x3464DC)
    static let lexBlueLight = Color(light: 0xE3EBFF, dark: 0x1A2749)
    static let lexBlueText = Color(light: 0x1C4FD4, dark: 0x98B6FF)

    // MARK: Green — success, primary CTA, "current"

    static let lexGreen = Color(light: 0x21B25C, dark: 0x2EC26B)
    static let lexGreenDark = Color(light: 0x168C47, dark: 0x1E9A50)
    static let lexGreenLight = Color(light: 0xDDF6E6, dark: 0x12321F)
    static let lexGreenText = Color(light: 0x128041, dark: 0x6FE0A0)

    // MARK: Red — destructive/error, "stale"

    static let lexRed = Color(light: 0xF0474D, dark: 0xFF5E64)
    static let lexRedDark = Color(light: 0xC72F37, dark: 0xD23F46)
    static let lexRedLight = Color(light: 0xFFE2E3, dark: 0x3B1A1E)
    static let lexRedText = Color(light: 0xC22830, dark: 0xFF9A9E)

    // MARK: Orange — streak flame, partial-credit, quests

    static let lexOrange = Color(light: 0xFF8A1F, dark: 0xFF9433)
    static let lexOrangeDark = Color(light: 0xDC6A00, dark: 0xDB7412)
    static let lexOrangeLight = Color(light: 0xFFEEDC, dark: 0x3A2510)
    static let lexOrangeText = Color(light: 0xC25C00, dark: 0xFFB672)

    // MARK: Gold — mastered node, currency-check warning

    static let lexGold = Color(light: 0xFFC61A, dark: 0xFFD042)
    static let lexGoldDark = Color(light: 0xDCA400, dark: 0xD5A612)
    static let lexGoldLight = Color(light: 0xFFF5D3, dark: 0x382F10)
    static let lexGoldText = Color(light: 0x9A7300, dark: 0xFFD966)

    // MARK: Purple — knowhow/debrief accent

    static let lexPurple = Color(light: 0x8A5CF6, dark: 0x9A74FF)
    static let lexPurpleDark = Color(light: 0x6A3EDC, dark: 0x7852EE)
    static let lexPurpleLight = Color(light: 0xEEE7FF, dark: 0x271E47)
    static let lexPurpleText = Color(light: 0x5E33CC, dark: 0xC4ABFF)

    // MARK: Misc

    /// Quoted/matched passage highlight.
    static let lexHighlight = Color(light: 0xFFE27A, dark: 0xFFD250, lightAlpha: 1, darkAlpha: 0.30)
    static let lexHighlightText = Color(light: 0x2A3040, dark: 0xF6F1DF)
    /// Rusty/cracked node base, empty heatmap tile.
    static let lexFaded = Color(light: 0xE2E6EE, dark: 0x283245)
    /// A translucent dark wash over a saturated fill (`.unit .warn`: `rgba(0,0,0,.2)`).
    static let lexScrim = Color(hex: 0x000000, alpha: 0.2)

    // MARK: Otter (Lex mascot) — fixed palette, no dark-mode override by design.

    static let lexOtter = Color(hex: 0xA8693F)
    static let lexOtterDark = Color(hex: 0x7B4827)
    static let lexOtterLight = Color(hex: 0xF4DEC4)

    /// Domain colour mapping (design-tokens.md, from the prototype's JS, not its CSS):
    /// Data protection → green, IP → purple, Contract → blue, Commercial torts → orange;
    /// unlisted domains default to blue.
    static func lexDomain(_ domain: String) -> Color {
        switch domain {
        case "Data protection": return .lexGreen
        case "Intellectual property": return .lexPurple
        case "Contract": return .lexBlue
        case "Commercial torts": return .lexOrange
        default: return .lexBlue
        }
    }

    /// The `-l` tint background for a domain, paired with `lexDomain(_:)`.
    static func lexDomainLight(_ domain: String) -> Color {
        switch domain {
        case "Data protection": return .lexGreenLight
        case "Intellectual property": return .lexPurpleLight
        case "Contract": return .lexBlueLight
        case "Commercial torts": return .lexOrangeLight
        default: return .lexBlueLight
        }
    }

    /// The `-d` shadow/darker shade for a domain, e.g. for a chunky-3D drop shadow.
    static func lexDomainDark(_ domain: String) -> Color {
        switch domain {
        case "Data protection": return .lexGreenDark
        case "Intellectual property": return .lexPurpleDark
        case "Contract": return .lexBlueDark
        case "Commercial torts": return .lexOrangeDark
        default: return .lexBlueDark
        }
    }

    /// The `-t` text-on-tint colour for a domain.
    static func lexDomainText(_ domain: String) -> Color {
        switch domain {
        case "Data protection": return .lexGreenText
        case "Intellectual property": return .lexPurpleText
        case "Contract": return .lexBlueText
        case "Commercial torts": return .lexOrangeText
        default: return .lexBlueText
        }
    }
}
