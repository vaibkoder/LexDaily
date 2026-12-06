import SwiftUI

// D1 — type tokens. Expressive UI text is SF Pro Rounded (the substitute for the prototype's
// Nunito); legal explanations, inputs and citations use calm SF Pro regular; quoted passages use
// New York (serif). Roles below scale with Dynamic Type (2026-09-26 readability pass).

extension Font {
    /// UI chrome, labels, buttons, body — SF Pro Rounded. Defaults to bold, since the
    /// prototype's base body text is already semibold-or-heavier.
    static func lexUI(_ size: CGFloat, weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }

    /// Document/legal quotes (`.doc`, `.quote`) — New York, the only regular-weight text.
    static func lexDoc(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .serif)
    }

    /// Export/debug textarea — monospaced.
    static func lexMono(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }
}

/// The named roles, so feature code reaches for a role rather than picking sizes/weights ad hoc.
///
/// Every role is built on a system **text style**, so it scales with Dynamic Type (up to the
/// accessibility sizes). Two voices:
/// - **Expressive** (SF Pro Rounded, heavy): headings, encouragement, buttons, labels.
/// - **Calm** (SF Pro, regular): legal explanations, question prompts, inputs and citations —
///   pair long text with `.lexReadingStyle()` for 1.5 line height.
/// Sizes at the default setting: titles 28, sections 22, body/inputs 17, supporting 15.
enum LexFont {
    /// Big celebratory title — e.g. "Session complete!" (28).
    static let hero = Font.system(.title, design: .rounded, weight: .black)
    /// Screen/section heading (22).
    static let heading = Font.system(.title2, design: .rounded, weight: .heavy)
    /// Smaller section heading inside a screen (20).
    static let subheading = Font.system(.title3, design: .rounded, weight: .heavy)
    /// Top-bar title (17).
    static let barTitle = Font.system(.headline, design: .rounded, weight: .heavy)
    /// Question/fact prompt — legal text, so the calm face, semibold for emphasis (17).
    static let prompt = Font.system(.body, design: .default, weight: .semibold)
    /// Default UI body text — friendly rounded, regular-ish weight (17).
    static let body = Font.system(.body, design: .rounded, weight: .medium)
    /// Emphasised UI label (row titles, option labels) (17).
    static let label = Font.system(.body, design: .rounded, weight: .bold)
    /// Legal explanations, feedback, inputs and citations — calm, regular (17).
    static let reading = Font.system(.body, design: .default, weight: .regular)
    /// Supporting/meta text, chips, captions (15).
    static let meta = Font.system(.subheadline, design: .rounded, weight: .semibold)
    /// Supporting text in the calm face — citation locators, source titles under a quote (15).
    static let metaReading = Font.system(.subheadline, design: .default, weight: .regular)
    /// Uppercase eyebrow label; pair with `.lexEyebrowStyle()` (13).
    static let eyebrow = Font.system(.footnote, design: .rounded, weight: .heavy)
    /// Button label; pair with `.lexButtonLabelStyle()` (16).
    static let button = Font.system(.callout, design: .rounded, weight: .black)
    /// Small button label (15).
    static let buttonSmall = Font.system(.subheadline, design: .rounded, weight: .heavy)
    /// FeedbackSheet heading (22).
    static let sheetHeading = Font.system(.title2, design: .rounded, weight: .black)
    /// FeedbackSheet body — explanations, so the calm face (17).
    static let sheetBody = Font.system(.body, design: .default, weight: .regular)
    /// Serif document/quote body — quoted passages from the user's sources (17).
    static let doc = Font.system(.body, design: .serif, weight: .regular)
    /// Big engraved numeral (streak hero) (34).
    static let bigNumeral = Font.system(.largeTitle, design: .rounded, weight: .black)
    /// Score tile number (28).
    static let scoreNumber = Font.system(.title, design: .rounded, weight: .black)
    /// Learn-path unit banner title (17).
    static let unitTitle = Font.system(.headline, design: .rounded, weight: .black)
    /// Path node label (13).
    static let nodeLabel = Font.system(.footnote, design: .rounded, weight: .bold)
    /// The coloured second line under a node label ("Needs a refresh", "New") (12).
    static let nodeSublabel = Font.system(.caption, design: .rounded, weight: .heavy)
}

/// 1.5 line height for long calm text (17pt body → ~25pt lines), scaled with Dynamic Type.
private struct LexReadingStyle: ViewModifier {
    var font: Font
    @ScaledMetric(relativeTo: .body) private var spacing: CGFloat = 4

    func body(content: Content) -> some View {
        content.font(font).lineSpacing(spacing)
    }
}

extension View {
    /// Calm reading text: the `reading` face (or another role) with 1.5 line height.
    func lexReadingStyle(_ font: Font = LexFont.reading) -> some View {
        modifier(LexReadingStyle(font: font))
    }
}

/// Letter-spacing for uppercase eyebrow/button labels (design-tokens.md: `.05-.09em`).
extension View {
    func lexEyebrowStyle() -> some View {
        textCase(.uppercase).tracking(0.9)
    }

    func lexButtonLabelStyle() -> some View {
        textCase(.uppercase).tracking(0.9)
    }
}
