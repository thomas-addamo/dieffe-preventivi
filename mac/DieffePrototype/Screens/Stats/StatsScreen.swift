import SwiftUI

/// La pagina Statistiche (PROGETTO.md §7.10): le cifre, i grafici e le classifiche
/// di oggi. Le cifre sono aperte sulla pagina; passando sui grafici il titolo del
/// riquadro racconta il mese sotto il puntatore, senza etichette che ballano.
///
///     (30 giorni · 3 mesi · 6 mesi ·[12 mesi]· Tutto)                    Importi IVA esclusa
///     Preventivi │ Valore accettati │ Conversione │ Valore medio │ Questo mese
///     ┌ Preventivi per mese ─────────┐ ┌ Valore accettato al mese ─────┐
///     ┌ Stati ───────┐ ┌ Clienti ───────────┐ ┌ Chi ne prepara di più ───┐
struct StatsScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var width: CGFloat = 1100

    var body: some View {
        @Bindable var model = model
        let stats = model.stats
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                FigureStrip(items: figures(stats))
                charts(stats)
                ranks(stats)
            }
            .padding(.horizontal, Theme.pageMargin)
            .padding(.top, 8)
            .padding(.bottom, 32)
            .frame(maxWidth: 1400)
            .frame(maxWidth: .infinity)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            .pageEntrance()
        }
        .scrollEdgeEffectStyle(.soft, for: .top)
        .safeAreaBar(edge: .top) {
            HStack(spacing: 12) {
                GlassTabs(items: StatsPeriod.allCases, selection: model.statsPeriod, title: \.rawValue, label: "Periodo",
                          help: { "Preventivi creati \($0.caption)" }) { period in
                    withAnimation(Motion.resolve(Motion.number, reduceMotion: reduceMotion)) { model.statsPeriod = period }
                }
                .frame(width: 430)
                Spacer(minLength: 8)
                Text("Lavori extra compresi, IVA esclusa")
                    .font(.df(.callout))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .padding(.horizontal, Theme.pageMargin)
            .padding(.vertical, 10)
        }
    }

    private func figures(_ stats: Stats) -> [FigureStrip.Item] {
        let change = stats.monthChange.map { change in
            change == 0 ? "come il mese scorso" : "\(change > 0 ? "+" : "−")\(Int(abs(change).rounded()))% sul mese scorso"
        }
        return [
            .init(label: "Preventivi", value: "\(stats.total)", detail: model.statsPeriod.caption),
            .init(label: "Valore accettati", value: Format.currencyWhole(stats.acceptedValue),
                  detail: Format.count(stats.accepted, "preventivo accettato", "preventivi accettati")),
            .init(label: "Conversione", value: stats.conversion.map { $0.formatted(.number.precision(.fractionLength(1)).locale(Format.numbers)) + "%" } ?? "–",
                  detail: stats.delivered == 0 ? "nessuno inviato" : "\(stats.accepted) accettati su \(stats.delivered) inviati"),
            .init(label: "Valore medio", value: Format.currencyWhole(stats.average), detail: "per preventivo"),
            .init(label: "Questo mese", value: "\(stats.thisMonth)", detail: change ?? "nessuno il mese scorso"),
        ]
    }

    @ViewBuilder
    private func charts(_ stats: Stats) -> some View {
        let layout = width >= 860 ? AnyLayout(HStackLayout(alignment: .top, spacing: 14)) : AnyLayout(VStackLayout(spacing: 14))
        layout {
            QuotesChart(months: stats.months)
            ValueChart(months: stats.months)
        }
    }

    @ViewBuilder
    private func ranks(_ stats: Stats) -> some View {
        let clients = RankCard(title: "Migliori clienti", detail: "Per valore accettato, \(model.statsPeriod.caption)", ranks: stats.clients,
                               format: Format.currencyWhole, open: openClient)
        let users = RankCard(title: "Chi ne prepara di più", detail: "Per numero di preventivi, \(model.statsPeriod.caption)", ranks: stats.users,
                             format: { "\(Int($0))" })
        if width >= 1080 {
            HStack(alignment: .top, spacing: 14) {
                StatesCard(states: stats.states, total: stats.total, caption: model.statsPeriod.caption)
                clients
                users
            }
            .fixedSize(horizontal: false, vertical: true)
        } else {
            VStack(spacing: 14) {
                StatesCard(states: stats.states, total: stats.total, caption: model.statsPeriod.caption)
                HStack(alignment: .top, spacing: 14) { clients; users }
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func openClient(_ name: String) {
        if let id = model.store.clients.first(where: { $0.name == name })?.id { model.showClient(id) }
    }
}

/// Una classifica: nome, barra in proporzione al primo, valore.
private struct RankCard: View {
    let title: String
    let detail: String
    let ranks: [Stats.Rank]
    let format: (Double) -> String
    var open: ((String) -> Void)?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ChartTitle(title: title, detail: detail)
            if ranks.isEmpty {
                Text("Nessun dato in questo periodo").font(.df(.callout)).foregroundStyle(.secondary)
            }
            VStack(spacing: 4) {
                ForEach(ranks) { rank in
                    if let open {
                        Button { open(rank.name) } label: { row(rank) }
                            .buttonStyle(RankButtonStyle())
                            .help("Apri la scheda di \(rank.name)")
                    } else {
                        row(rank)
                    }
                }
            }
            .padding(.horizontal, -8)
            .animation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion), value: ranks.map(\.id))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .card(padding: 18)
    }

    private func row(_ rank: Stats.Rank) -> some View {
        VStack(spacing: 6) {
            HStack(spacing: 8) {
                Text(rank.name).lineLimit(1)
                Spacer(minLength: 8)
                Text(format(rank.value)).fontWeight(.semibold).monospacedDigit().contentTransition(.numericText(value: rank.value)).fixedSize()
            }
            .font(.df(.callout))
            ProgressLine(value: rank.value / max(ranks.first?.value ?? 1, 1) * 100, height: 5)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

private struct RankButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { StyleBody(configuration: configuration) }

    private struct StyleBody: View {
        @State private var hovering = false
        let configuration: Configuration

        var body: some View {
            configuration.label
                .background(.primary.opacity(configuration.isPressed ? 0.09 : hovering ? 0.05 : 0), in: .rect(cornerRadius: 9))
                .onHover { hovering = $0 }
                .animation(Motion.snappy, value: hovering)
        }
    }
}
