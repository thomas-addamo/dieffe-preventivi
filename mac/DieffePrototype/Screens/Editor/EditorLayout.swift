import SwiftUI

/// Una colonna a tutta larghezza: ogni pezzo si misura una volta sola.
/// `VStack` prova più misure per ogni figlio (minima, massima, ideale) e cerca
/// gli allineamenti fin dentro le righe: qui non serve e, mentre si ridimensiona
/// la finestra o si apre un pannello, costava più di tutto il resto.
struct Column: Layout {
    var spacing: CGFloat = 0
    /// Oltre questa larghezza la colonna resta al centro.
    var maxWidth: CGFloat = .infinity

    struct Cache {
        var width: CGFloat = -1
        var heights: [CGFloat] = []
    }

    func makeCache(subviews: Subviews) -> Cache { Cache() }
    func updateCache(_ cache: inout Cache, subviews: Subviews) { cache = Cache() }

    private func measure(_ width: CGFloat, _ subviews: Subviews, _ cache: inout Cache) {
        guard cache.width != width || cache.heights.count != subviews.count else { return }
        cache.width = width
        cache.heights = subviews.map { $0.sizeThatFits(.init(width: width, height: nil)).height }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
        let width = proposal.width ?? 800
        measure(min(width, maxWidth), subviews, &cache)
        return CGSize(width: width, height: cache.heights.reduce(0, +) + spacing * CGFloat(max(subviews.count - 1, 0)))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) {
        let width = min(bounds.width, maxWidth)
        measure(width, subviews, &cache)
        let x = bounds.minX + (bounds.width - width) / 2
        var y = bounds.minY
        for (view, height) in zip(subviews, cache.heights) {
            view.place(at: CGPoint(x: x, y: y), proposal: .init(width: width, height: height))
            y += height + spacing
        }
    }

    func explicitAlignment(of guide: HorizontalAlignment, in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGFloat? { nil }
    func explicitAlignment(of guide: VerticalAlignment, in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGFloat? { nil }
}

/// Mentre si scorre, le righe che passano sotto il puntatore non si accendono:
/// si accende solo quella che resta lì alla fine.
@MainActor
final class HoverGate {
    static let shared = HoverGate()
    private var waiting: [UUID: () -> Void] = [:]

    var isScrolling = false {
        didSet {
            guard !isScrolling, oldValue else { return }
            let ready = waiting.values
            waiting = [:]
            ready.forEach { $0() }
        }
    }

    fileprivate func change(_ id: UUID, _ inside: Bool, _ set: @escaping (Bool) -> Void) {
        waiting[id] = nil
        if inside, isScrolling { waiting[id] = { set(true) } } else { set(inside) }
    }
}

extension View {
    /// Come `onHover`, ma fermo durante lo scorrimento.
    func calmHover(_ hovering: Binding<Bool>) -> some View { modifier(CalmHover(hovering: hovering)) }
}

private struct CalmHover: ViewModifier {
    @Binding var hovering: Bool
    @State private var id = UUID()

    func body(content: Content) -> some View {
        content
            .onHover { inside in
                HoverGate.shared.change(id, inside) { if hovering != $0 { hovering = $0 } }
            }
            .onDisappear { HoverGate.shared.change(id, false) { _ in } }
    }
}
