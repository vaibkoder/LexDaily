import Foundation
import SwiftUI

// D1 — a one-shot celebration particle overlay (screens.md "ConfettiOverlay"), shown once
// over the session-complete screen. Purely decorative: private randomness, no state to own.

struct ConfettiOverlay: View {
    private struct Piece: Identifiable {
        let id = UUID()
        let x: CGFloat
        let delay: Double
        let color: Color
        let rotation: Double
    }

    @State private var animate = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let pieces: [Piece]

    init(pieceCount: Int = 24) {
        let colors: [Color] = [.lexBlue, .lexGreen, .lexOrange, .lexGold, .lexPurple]
        pieces = (0..<pieceCount).map { i in
            Piece(
                x: CGFloat.random(in: 0...1),
                delay: Double.random(in: 0...0.4),
                color: colors[i % colors.count],
                rotation: Double.random(in: 0...360)
            )
        }
    }

    var body: some View {
        // Reduce Motion: no falling particles at all — the screen's words carry the celebration.
        if !reduceMotion { particles }
    }

    private var particles: some View {
        GeometryReader { geo in
            ZStack {
                ForEach(pieces) { piece in
                    RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                        .fill(piece.color)
                        .frame(width: 6, height: 10)
                        .rotationEffect(.degrees(piece.rotation))
                        .position(x: piece.x * geo.size.width, y: animate ? geo.size.height + 20 : -20)
                        .animation(.easeIn(duration: 1.4).delay(piece.delay), value: animate)
                }
            }
        }
        .allowsHitTesting(false)
        .onAppear { animate = true }
    }
}

#Preview {
    ZStack {
        Color.lexBackground
        ConfettiOverlay()
    }
}
