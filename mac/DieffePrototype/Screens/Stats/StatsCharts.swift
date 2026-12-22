import Charts
import SwiftUI

/// Titolo di un riquadro e, sotto, una riga che spiega cosa si vede.
struct ChartTitle: View {
    let title: String
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title).font(.df(.headline)).accessibilityAddTraits(.isHeader)
            Text(detail).font(.df(.footnote)).foregroundStyle(.secondary).lineLimit(1)
        }
    }
}

/// La cifra del riquadro: il totale, o il mese sotto il puntatore. Ha un posto
/// fisso, così il grafico non si muove mai.
private struct ChartFigure: View {
    let value: String
    let caption: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 7) {
            Text(value)
                .font(.df(size: 22, weight: .bold, relativeTo: .title2))
                .monospacedDigit()
                .contentTransition(.numericText())
            Text(caption).font(.df(.callout)).foregroundStyle(.secondary)
        }
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }
}

private enum MonthText {
    private static let it = Locale(identifier: "it_IT")
    static func short(_ date: Date) -> String { date.formatted(.dateTime.month(.abbreviated).locale(it)) }
    static func long(_ date: Date) -> String { date.formatted(.dateTime.month(.wide).year().locale(it)) }
}

/// Il mese sotto il puntatore. Un velo sopra tutto il grafico: si legge anche
/// dove la colonna è bassa o non c'è.
private struct MonthHover: ViewModifier {
    let months: [Stats.Month]
    @Binding var selected: Date?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.chartOverlay { chart in
            GeometryReader { box in
                Rectangle().fill(.clear).contentShape(.rect)
                    .onContinuousHover { phase in
                        switch phase {
                        case .active(let point):
                            guard let frame = chart.plotFrame.map({ box[$0] }), frame.width > 0,
                                  point.x >= frame.minX, point.x <= frame.maxX else { return look(nil) }
                            let date = chart.value(atX: point.x - frame.minX, as: Date.self)
                            look(date.flatMap { date in months.last { $0.start <= date } }?.start)
                        case .ended: look(nil)
                        }
                    }
            }
        }
    }

    private func look(_ date: Date?) {
        guard date != selected else { return }
        withAnimation(Motion.resolve(Motion.snappy, reduceMotion: reduceMotion)) { selected = date }
    }
}

private let chartHeight: CGFloat = 200

/// Colonne impilate: quanti preventivi al mese, divisi per stato.
struct QuotesChart: View {
    let months: [Stats.Month]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selected: Date?
    @State private var grown = false

    private var focus: Stats.Month? { months.first { $0.start == selected } }

    private func count(_ status: QuoteStatus) -> Int {
        focus.map { $0.counts[status] ?? 0 } ?? months.reduce(0) { $0 + ($1.counts[status] ?? 0) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ChartTitle(title: "Preventivi per mese", detail: "Creati negli ultimi 12 mesi, per stato di oggi")
            ChartFigure(value: "\(focus?.total ?? months.reduce(0) { $0 + $1.total })",
                        caption: focus.map { "in \(MonthText.long($0.start))" } ?? "in 12 mesi")
            legend
            Chart(months) { month in
                ForEach(Stats.charted, id: \.self) { status in
                    BarMark(x: .value("Mese", month.start, unit: .month),
                            y: .value("Preventivi", grown ? month.counts[status] ?? 0 : 0), width: .ratio(0.62))
                        .foregroundStyle(status.color)
                        .opacity(selected == nil || selected == month.start ? 1 : 0.35)
                        .accessibilityLabel("\(MonthText.long(month.start)), \(status.pluralLabel)")
                        .accessibilityValue("\(month.counts[status] ?? 0)")
                }
                .cornerRadius(3)
            }
            .chartYScale(domain: 0...Double(max(months.map(\.total).max() ?? 0, 4)))
            .chartXAxis { monthAxis }
            .chartYAxis {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { value in
                    AxisGridLine().foregroundStyle(.primary.opacity(0.08))
                    AxisValueLabel { if let n = value.as(Int.self) { Text("\(n)").font(.df(.footnote)).monospacedDigit() } }
                }
            }
            .modifier(MonthHover(months: months, selected: $selected))
            .frame(height: chartHeight)
        }
        .card(padding: 18)
        .task { await grow(reduceMotion) { grown = true } }
    }

    private var legend: some View {
        HStack(spacing: 14) {
            ForEach(Stats.charted, id: \.self) { status in
                HStack(spacing: 5) {
                    Circle().fill(status.color).frame(width: 8, height: 8)
                    Text(status.pluralLabel).foregroundStyle(.secondary)
                    Text("\(count(status))").fontWeight(.semibold).monospacedDigit().contentTransition(.numericText(value: Double(count(status))))
                }
                .accessibilityElement(children: .combine)
            }
        }
        .font(.df(.footnote))
        .lineLimit(1)
        .fixedSize()
    }
}

/// Linea: il valore dei preventivi accettati, mese per mese.
struct ValueChart: View {
    let months: [Stats.Month]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selected: Date?
    @State private var grown = false

    private var focus: Stats.Month? { months.first { $0.start == selected } }
    private var best: Stats.Month? { months.max { $0.accepted < $1.accepted }.flatMap { $0.accepted > 0 ? $0 : nil } }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ChartTitle(title: "Valore accettato al mese", detail: "Preventivi accettati negli ultimi 12 mesi")
            ChartFigure(value: Format.currencyWhole(focus?.accepted ?? months.reduce(0) { $0 + $1.accepted }),
                        caption: focus.map { "in \(MonthText.long($0.start))" } ?? "in 12 mesi")
            Text(best.map { "Il mese migliore: \(MonthText.long($0.start)), \(Format.currencyWhole($0.accepted))" } ?? "Nessun preventivo accettato")
                .font(.df(.footnote))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Chart {
                ForEach(months) { month in
                    let value = grown ? month.accepted : 0
                    AreaMark(x: .value("Mese", month.start, unit: .month), y: .value("Valore", value))
                        .foregroundStyle(LinearGradient(colors: [.green.opacity(0.22), .green.opacity(0.02)], startPoint: .top, endPoint: .bottom))
                        .accessibilityHidden(true)
                    LineMark(x: .value("Mese", month.start, unit: .month), y: .value("Valore", value))
                        .foregroundStyle(.green)
                        .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                        .accessibilityLabel(MonthText.long(month.start))
                        .accessibilityValue(Format.currencyWhole(month.accepted))
                }
                .interpolationMethod(.monotone)
                if let focus {
                    RuleMark(x: .value("Mese", focus.start, unit: .month))
                        .foregroundStyle(.primary.opacity(0.18))
                        .lineStyle(StrokeStyle(lineWidth: 1))
                        .accessibilityHidden(true)
                    PointMark(x: .value("Mese", focus.start, unit: .month), y: .value("Valore", focus.accepted))
                        .symbol {
                            Circle().fill(.green).frame(width: 9, height: 9)
                                .overlay(Circle().stroke(Theme.cardFill, lineWidth: 2))
                        }
                        .accessibilityHidden(true)
                }
            }
            .chartYScale(domain: 0...max(best?.accepted ?? 0, 1_000) * 1.08)
            .chartXAxis { monthAxis }
            .chartYAxis {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { value in
                    AxisGridLine().foregroundStyle(.primary.opacity(0.08))
                    AxisValueLabel { if let n = value.as(Double.self) { Text(Format.compactCurrency(n)).font(.df(.footnote)).monospacedDigit() } }
                }
            }
            .modifier(MonthHover(months: months, selected: $selected))
            .frame(height: chartHeight)
        }
        .card(padding: 18)
        .task { await grow(reduceMotion) { grown = true } }
    }
}

/// I grafici crescono dal basso appena la pagina è entrata.
@MainActor
private func grow(_ reduceMotion: Bool, _ change: () -> Void) async {
    if reduceMotion { return change() }
    try? await Task.sleep(for: .milliseconds(150))
    withAnimation(.smooth(duration: 0.6)) { change() }
}

private var monthAxis: some AxisContent {
    AxisMarks(values: .stride(by: .month)) { value in
        AxisValueLabel(centered: true) {
            if let date = value.as(Date.self) { Text(MonthText.short(date)).font(.df(.footnote)).fixedSize() }
        }
    }
}

/// L'anello degli stati, con accanto nomi, numeri e percentuali.
struct StatesCard: View {
    let states: [(status: QuoteStatus, count: Int)]
    let total: Int
    let caption: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selected: QuoteStatus?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ChartTitle(title: "Distribuzione degli stati", detail: "Preventivi creati \(caption)")
            if states.isEmpty {
                Text("Nessun dato in questo periodo").font(.df(.callout)).foregroundStyle(.secondary)
            } else {
                HStack(spacing: 18) {
                    ring.frame(width: 138, height: 138)
                    VStack(spacing: 1) {
                        ForEach(states, id: \.status) { row($0.status, $0.count) }
                    }
                    .frame(maxWidth: 260)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .card(padding: 18)
        // Cambiando periodo uno stato può sparire.
        .onChange(of: states.map(\.status)) { _, shown in if let selected, !shown.contains(selected) { self.selected = nil } }
    }

    private var ring: some View {
        let shown = selected.flatMap { status in states.first { $0.status == status } }
        return Chart(states, id: \.status) { item in
            SectorMark(angle: .value("Preventivi", item.count), innerRadius: .ratio(0.66), angularInset: 1.2)
                .cornerRadius(3)
                .foregroundStyle(item.status.color)
                .opacity(selected == nil || selected == item.status ? 1 : 0.3)
        }
        .chartLegend(.hidden)
        .overlay {
            VStack(spacing: 0) {
                Text("\(shown?.count ?? total)")
                    .font(.df(size: 24, weight: .bold, relativeTo: .title2))
                    .monospacedDigit()
                    .contentTransition(.numericText(value: Double(shown?.count ?? total)))
                Text(shown.map { $0.count == 1 ? $0.status.label.lowercased() : $0.status.pluralLabel.lowercased() } ?? "in tutto")
                    .font(.df(.footnote)).foregroundStyle(.secondary)
            }
            .allowsHitTesting(false)
        }
        .onContinuousHover { phase in
            switch phase {
            case .active(let point): look(status(at: point))
            case .ended: look(nil)
            }
        }
        .accessibilityHidden(true) // gli stessi numeri sono nell'elenco accanto
    }

    private func status(at point: CGPoint) -> QuoteStatus? {
        let x = point.x - 69, y = point.y - 69
        guard (40...74).contains(hypot(x, y)) else { return nil }
        let turn = (atan2(x, -y) / (2 * .pi) + 1).truncatingRemainder(dividingBy: 1)
        var sum = 0.0
        return states.first { sum += Double($0.count) / Double(max(total, 1)); return turn < sum }?.status
    }

    private func row(_ status: QuoteStatus, _ count: Int) -> some View {
        HStack(spacing: 7) {
            Circle().fill(status.color).frame(width: 9, height: 9)
            Text(status.pluralLabel).lineLimit(1)
            Spacer(minLength: 6)
            Text("\(count)").fontWeight(.semibold).contentTransition(.numericText(value: Double(count)))
            Text("\(Int((Double(count) / Double(max(total, 1)) * 100).rounded()))%")
                .foregroundStyle(.secondary)
                .frame(width: 38, alignment: .trailing)
        }
        .font(.df(.callout))
        .monospacedDigit()
        .padding(.horizontal, 8)
        .frame(height: 27)
        .background(.primary.opacity(selected == status ? 0.06 : 0), in: .capsule)
        .contentShape(.rect)
        .onHover { look($0 ? status : nil) }
        .accessibilityElement(children: .combine)
    }

    private func look(_ status: QuoteStatus?) {
        guard status != selected else { return }
        withAnimation(Motion.resolve(Motion.snappy, reduceMotion: reduceMotion)) { selected = status }
    }
}
