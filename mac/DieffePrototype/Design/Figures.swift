import SwiftUI

/// Una fila di numeri aperta sulla pagina, divisi da linee sottili, come nella
/// Home: niente riquadri. Un clic porta dove il numero si può cambiare.
struct FigureStrip: View {
    struct Item: Identifiable {
        let label: String
        let value: String
        var detail: String?
        var tone: Color = .primary
        var bar: Bar?
        var action: (() -> Void)?
        var id: String { label }
    }

    struct Bar {
        let value: Double
        var expected: Double?
        var color: Color = .accentColor
    }

    let items: [Item]

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                if index > 0 { Rectangle().fill(Theme.hairline).frame(width: 0.5).padding(.vertical, 8) }
                FigureCell(item: item)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        // Il testo del primo numero si allinea al bordo della pagina.
        .padding(.horizontal, -FigureCell.inset)
    }
}

private struct FigureCell: View {
    static let inset: CGFloat = 16
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let item: FigureStrip.Item
    @State private var hovering = false

    var body: some View {
        if let action = item.action {
            Button(action: action) { content }
                .buttonStyle(.plain)
                .onHover { hovering = $0 }
                .animation(Motion.snappy, value: hovering)
        } else {
            content
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(item.label)
                .font(.df(.callout).weight(.medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Text(item.value)
                .font(.df(size: 22, weight: .bold, relativeTo: .title2))
                .monospacedDigit()
                .foregroundStyle(item.tone)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .contentTransition(.numericText())
                .animation(Motion.resolve(Motion.number, reduceMotion: reduceMotion), value: item.value)
            if let bar = item.bar {
                ProgressLine(value: bar.value, expected: bar.expected, color: bar.color).padding(.vertical, 3)
            }
            if let detail = item.detail {
                Text(detail)
                    .font(.df(.footnote))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(.primary.opacity(hovering ? 0.05 : 0), in: .rect(cornerRadius: 10))
        .contentShape(.rect(cornerRadius: 10))
        .padding(.horizontal, Self.inset - 10)
        .accessibilityElement(children: .combine)
    }
}

/// Barra di avanzamento, con la tacca di dove si dovrebbe essere oggi.
struct ProgressLine: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let value: Double
    var expected: Double?
    var color: Color = .accentColor
    var height: CGFloat = 6

    var body: some View {
        GeometryReader { box in
            let width = box.size.width
            ZStack(alignment: .leading) {
                Capsule().fill(.primary.opacity(0.09))
                Capsule().fill(color.gradient)
                    .frame(width: value <= 0 ? 0 : max(height, width * min(100, value) / 100))
                if let expected, expected > 0, expected < 100 {
                    Capsule().fill(.primary.opacity(0.55))
                        .frame(width: 2, height: height + 4)
                        .offset(x: width * expected / 100 - 1)
                }
            }
            .frame(maxHeight: .infinity)
        }
        .frame(height: height)
        .animation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion), value: value)
        .help(expected.map { "Atteso oggi: \(Int($0.rounded()))%" } ?? "")
        .accessibilityElement()
        .accessibilityLabel("Avanzamento")
        .accessibilityValue("\(Int(value.rounded())) per cento")
    }
}
