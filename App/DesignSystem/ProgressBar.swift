import SwiftUI

// D1 — a fill-track progress indicator (screens.md "ProgressBar"): the session top-bar
// (blue on white track) or a colored quest/badge fill.

struct ProgressBar: View {
    /// 0...1
    var progress: Double
    var tint: Color = .lexBlue
    var track: Color = .lexSurface2
    var height: CGFloat = 8

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(track)
                Capsule()
                    .fill(tint)
                    .frame(width: max(0, min(1, progress)) * geo.size.width)
            }
        }
        .frame(height: height)
    }
}

#Preview {
    VStack(spacing: 12) {
        ProgressBar(progress: 0.4)
        ProgressBar(progress: 0.75, tint: .lexOrange)
    }
    .padding()
}
