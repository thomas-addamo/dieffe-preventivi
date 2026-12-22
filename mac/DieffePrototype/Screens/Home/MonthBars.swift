import SwiftUI

/// I 6 mesi in colonne nel riquadro della Home. Disegnate da noi e non con
/// Swift Charts: lì l'importo che compariva sopra una colonna faceva
/// ricalcolare tutto il grafico, che saltava sotto il puntatore.
/// Qui ogni cosa ha il suo posto fisso: una riga in alto per l'importo (che
/// scivola da un mese all'altro), le colonne, i nomi dei mesi.
struct MonthBars: View {
    let months: [HomeInsights.Month]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Il mese sotto il puntatore; nil = nessuno (in evidenza c'è il mese in corso).
    @State private var hovered: Int?
    /// L'ultimo guardato: uscendo, l'importo svanisce dov'è invece di spostarsi.
    @State private var lastHovered = 0
    @State private var width: CGFloat = 280

    private static let wide: Date.FormatStyle = .dateTime.month(.wide).year().locale(Locale(identifier: "it_IT"))
    private static let short: Date.FormatStyle = .dateTime.month(.abbreviated).locale(Locale(identifier: "it_IT"))
    private static let valueHeight: CGFloat = 20

    private var highlighted: Int { hovered ?? months.count - 1 }
    private var highest: Double { max(months.map(\.accepted).max() ?? 1, 1) }
    private var column: CGFloat { width / CGFloat(max(months.count, 1)) }

    var body: some View {
        VStack(spacing: 0) {
            value
            HStack(spacing: 0) {
                ForEach(Array(months.enumerated()), id: \.element.id) { index, month in
                    bar(month, isOn: index == highlighted)
                }
            }
        }
        .contentShape(.rect)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        // Un solo riconoscitore per tutte le colonne: tra una e l'altra non ci sono buchi.
        .onContinuousHover { phase in
            switch phase {
            case .active(let point): look(at: min(max(Int(point.x / column), 0), months.count - 1))
            case .ended: look(at: nil)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Valore accettato negli ultimi 6 mesi")
    }

    private var value: some View {
        SlidingLabel(center: column * (CGFloat(lastHovered) + 0.5)) {
            Text(months.indices.contains(lastHovered) ? Format.compactCurrency(months[lastHovered].accepted) : "")
                .font(.df(size: 12.5, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(.white)
                .fixedSize()
                // La cifra cambia di colpo mentre scivola: in dissolvenza, per un
                // attimo si vedevano due importi uno sull'altro.
                .contentTransition(.identity)
        }
        .frame(height: Self.valueHeight, alignment: .top)
        .opacity(hovered == nil ? 0 : 1)
        .accessibilityHidden(true)
    }

    private func bar(_ month: HomeInsights.Month, isOn: Bool) -> some View {
        VStack(spacing: 7) {
            GeometryReader { area in
                let thickness = min(area.size.width * 0.56, 28)
                Capsule()
                    .fill(.white.opacity(isOn ? 1 : 0.38))
                    // Un mese senza accettati resta visibile come un puntino.
                    .frame(width: thickness, height: max(area.size.height * month.accepted / highest, min(thickness, 6)))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            }
            Text(month.start.formatted(Self.short).replacingOccurrences(of: ".", with: "").capitalized)
                .font(.df(size: 11.5, weight: .semibold))
                .foregroundStyle(.white.opacity(isOn ? 1 : 0.65))
                .lineLimit(1)
                .fixedSize()
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(month.start.formatted(Self.wide))
        .accessibilityValue(Format.currencyWhole(month.accepted))
    }

    private func look(at index: Int?) {
        guard index != hovered else { return }
        // Entrando da fuori l'importo compare già sopra il suo mese.
        if hovered == nil, let index { lastHovered = index }
        withAnimation(Motion.resolve(Motion.snappy, reduceMotion: reduceMotion)) {
            hovered = index
            if let index { lastHovered = index }
        }
    }
}

/// Mette un'etichetta con il centro su `center`, senza uscire dai lati.
private struct SlidingLabel: Layout {
    var center: CGFloat
    var animatableData: CGFloat {
        get { center }
        set { center = newValue }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        CGSize(width: proposal.width ?? 0, height: subviews.first?.sizeThatFits(.unspecified).height ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let label = subviews.first else { return }
        let half = label.sizeThatFits(.unspecified).width / 2
        let x = min(max(center, half), max(bounds.width - half, half))
        label.place(at: CGPoint(x: bounds.minX + x, y: bounds.minY), anchor: .top, proposal: .unspecified)
    }
}
