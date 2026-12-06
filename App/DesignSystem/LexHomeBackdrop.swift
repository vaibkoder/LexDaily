import SwiftUI

/// RD1 — Home backdrop (readability scorecard H1–H5): a minimalist wash of soft, overlapping
/// rounded shapes behind the Learn path — "gentle hills/pebbles", tinted from the existing colour
/// tokens at very low opacity. It is near-invisible behind the header and the "Today's session"
/// card (both sit on opaque surfaces anyway, so the wash never touches their text), and a little
/// more visible in the band where the lesson path runs.
///
/// Attached with `.background(LexHomeBackdrop())` on the scrolling content's own `VStack`, so it
/// takes exactly that view's size: it scrolls with the content, never widens it, and — because the
/// pattern below is a small vertical tile repeated as many times as the given height needs — it
/// covers any content height with no seam and no gap at the bottom, however many units are on
/// screen. The tile positions are a pure function of integers (`seededUnit`), never `Double.random`,
/// so the same content height always draws the same pattern.
struct LexHomeBackdrop: View {
    var body: some View {
        // Resolved here, on the main actor (`body` is `@MainActor`) — `Color.lexBlue` etc. are
        // main-actor-isolated declarations in the (frozen, not ours to edit) design-token file, so
        // they can't be read from inside the Canvas closure below, which Canvas may invoke off the
        // main actor. A `let` array of `Color` is `Sendable`, so capturing it into that closure —
        // and passing it on into the `nonisolated` `draw` — is fine.
        let palette: [Color] = [.lexBlue, .lexGreen, .lexPurple, .lexOrange, .lexGold]
        Canvas { context, size in
            LexHomeBackdrop.draw(in: &context, size: size, palette: palette)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // Plain (non-isolated) constants: `draw(in:size:palette:)` below runs off the main actor when
    // Canvas renders asynchronously, so nothing it touches — including these — can be actor-isolated.

    /// One repeating vertical band of the pattern. Comfortably bigger than a blob's radius, so a
    /// deep scroll doesn't stack many tiles' blobs on top of one another into a busy patch.
    nonisolated private static let tileHeight: CGFloat = 280
    /// Blobs per tile — few enough that overlaps still read as a soft wash, not a pattern.
    nonisolated private static let blobsPerTile = 3
    /// Below this y the wash is fully faded out (header + "Today" card sit here).
    nonisolated private static let fadeInEnd: CGFloat = 340
    /// Over this many points, opacity ramps from 0 up to its steady value.
    nonisolated private static let fadeSpan: CGFloat = 160
    /// Peak per-blob opacity once faded in — deliberately faint; even where several blobs overlap
    /// (worst case several tiles down a long scroll) the stack should stay a quiet wash, never a
    /// "pattern" you'd notice before the foreground content.
    nonisolated private static let peakOpacity: Double = 0.08

    /// Pure function of the canvas size and palette only — Canvas may invoke its renderer off the
    /// main actor, so this must not touch any shared/mutable state (a prior crash here came from
    /// exactly that).
    nonisolated private static func draw(in context: inout GraphicsContext, size: CGSize, palette: [Color]) {
        guard size.width > 1, size.height > 1, !palette.isEmpty else { return }
        let tileCount = Int((size.height / tileHeight).rounded(.up)) + 1

        for tileIndex in 0..<tileCount {
            let tileTop = CGFloat(tileIndex) * tileHeight
            for blobIndex in 0..<blobsPerTile {
                let hx = seededUnit(tileIndex, blobIndex * 4 + 1)
                let hy = seededUnit(tileIndex, blobIndex * 4 + 2)
                let hr = seededUnit(tileIndex, blobIndex * 4 + 3)
                let hc = seededUnit(tileIndex, blobIndex * 4 + 4)

                let cy = tileTop + tileHeight * (0.1 + hy * 0.8)
                guard cy < size.height + tileHeight * 0.5 else { continue }

                let fade = fadeFactor(for: cy)
                guard fade > 0.01 else { continue }

                let cx = size.width * (0.06 + hx * 0.88)
                let radius = size.width * (0.09 + hr * 0.08)
                let color = palette[Int(hc * Double(palette.count)) % palette.count]

                let rect = CGRect(x: cx - radius, y: cy - radius, width: radius * 2, height: radius * 2)
                context.opacity = peakOpacity * fade
                context.fill(Path(ellipseIn: rect), with: .color(color))
            }
        }
        context.opacity = 1
    }

    /// 0 through the header/"Today" band, ramping to 1 by the time the lesson path starts.
    nonisolated private static func fadeFactor(for y: CGFloat) -> Double {
        if y <= fadeInEnd { return 0 }
        if y >= fadeInEnd + fadeSpan { return 1 }
        return Double((y - fadeInEnd) / fadeSpan)
    }

    /// Deterministic pseudo-random value in [0, 1), a pure function of two integers — the "seed" in
    /// "seeded, not random per render". No `RandomNumberGenerator`, no captured state.
    nonisolated private static func seededUnit(_ a: Int, _ b: Int) -> Double {
        var x = UInt64(bitPattern: Int64(a) &* 374_761_393 &+ Int64(b) &* 668_265_263 &+ 1)
        x = (x ^ (x >> 13)) &* 1_274_126_177
        x ^= x >> 16
        return Double(x % 10_000) / 10_000.0
    }
}
