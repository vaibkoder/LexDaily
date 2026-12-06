import SwiftUI

// D1 — radii, spacing and border tokens (design-tokens.md "Corner radii & border widths",
// "Spacing rhythm", "Borders & the chunky 3D pattern").

enum LexRadius {
    /// Small chip/tag corner.
    static let xs: CGFloat = 7
    /// Pill / small button / select input.
    static let sm: CGFloat = 12
    /// ChunkyButton / card / tile default.
    static let md: CGFloat = 14
    /// Large card, nugget card, unit banner.
    static let lg: CGFloat = 16
    /// "Today" hero card, question-bank card.
    static let xl: CGFloat = 18
}

enum LexSpacing {
    static let xs: CGFloat = 4
    static let sm: CGFloat = 8
    static let md: CGFloat = 12
    static let lg: CGFloat = 16
    static let xl: CGFloat = 20
    /// The 16pt screen-edge gutter (matches iOS HIG default margin).
    static let gutter: CGFloat = 16
}

enum LexBorder {
    /// Default component border (cards, buttons, chips, inputs, tiles).
    static let standard: CGFloat = 2
    /// "Chunky" bottom-edge emphasis (`.card.b4`, `.tile`, `.opt`, `.goal`).
    static let chunky: CGFloat = 4
}

/// The "chunky 3D" drop-shadow offsets, which scale with element size (design-tokens.md).
enum LexChunkyOffset {
    /// Buttons / pills.
    static let button: CGFloat = 4
    /// Hero cards (`.today`).
    static let hero: CGFloat = 5
    /// Circular path nodes, big streak flame.
    static let circleLarge: CGFloat = 6
    /// Small circular icons.
    static let circleSmall: CGFloat = 3
}
