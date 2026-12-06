import SwiftUI

// D1 — the concept-triage stacked-card deck (screens.md "SwipeCardStack"): cards stacked
// behind the top card, which the triage feature drives with a swipe gesture. This
// view stays dumb: it renders whatever `content` is given for each item and reports swipes.

struct SwipeCardStack<Item: Identifiable, CardContent: View>: View {
    var items: [Item]
    @ViewBuilder var content: (Item) -> CardContent
    var onSwipe: (Item, _ keep: Bool) -> Void

    @State private var dragOffset: CGSize = .zero

    var body: some View {
        ZStack {
            ForEach(Array(items.prefix(3).enumerated().reversed()), id: \.element.id) { index, item in
                let isTop = index == 0
                content(item)
                    .background(Color.lexSurface)
                    .overlay(
                        RoundedRectangle(cornerRadius: LexRadius.lg, style: .continuous)
                            .strokeBorder(Color.lexLine, lineWidth: LexBorder.standard)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: LexRadius.lg, style: .continuous))
                    .scaleEffect(1 - CGFloat(index) * 0.04)
                    .offset(y: CGFloat(index) * 8)
                    .offset(isTop ? dragOffset : .zero)
                    .rotationEffect(.degrees(isTop ? Double(dragOffset.width / 20) : 0))
                    .gesture(
                        isTop
                            ? DragGesture()
                                .onChanged { dragOffset = $0.translation }
                                .onEnded { value in
                                    let keep = value.translation.width > 0
                                    if abs(value.translation.width) > 90 {
                                        onSwipe(item, keep)
                                    }
                                    dragOffset = .zero
                                }
                            : nil
                    )
                    .animation(.spring(response: 0.3, dampingFraction: 0.8), value: dragOffset)
            }
        }
    }
}

#Preview {
    struct Demo: Identifiable { let id: Int; let text: String }
    let demo = [Demo(id: 1, text: "Keep this concept?"), Demo(id: 2, text: "Next")]
    return SwipeCardStack(items: demo, content: { item in
        Text(item.text).font(LexFont.body).padding().frame(width: 240, height: 160)
    }, onSwipe: { _, _ in })
    .padding()
}
