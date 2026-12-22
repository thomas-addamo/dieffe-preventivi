import Charts
import SwiftUI

// Le schede della Home. Stessa grafica dell'iPhone (ios/Dieffe/Native/Home/
// HomeDashboard.swift), con in più quello che sul Mac ci si aspetta: il
// passaggio del puntatore, il clic destro, il grafico che risponde al mouse.

// MARK: - Sfondo

/// Sfumatura del marchio dietro la parte alta della Home, come sull'iPhone ma
/// più leggera: sul Mac la pagina è grande e il colore deve restare un accenno.
struct HomeBackground: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let dark = scheme == .dark
        MeshGradient(
            width: 3, height: 3,
            points: [[0, 0], [0.5, 0], [1, 0],
                     [0, 0.5], [0.55, 0.45], [1, 0.5],
                     [0, 1], [0.5, 1], [1, 1]],
            colors: dark
                ? [.init(hex: 0x1E3A8A), .init(hex: 0x312E81), .init(hex: 0x4C1D95),
                   .init(hex: 0x1E40AF), .init(hex: 0x3730A3), .init(hex: 0x5B21B6),
                   Theme.pageFill, Theme.pageFill, Theme.pageFill]
                : [.init(hex: 0xBFDBFE), .init(hex: 0xC7D2FE), .init(hex: 0xDDD6FE),
                   .init(hex: 0xDBEAFE), .init(hex: 0xE0E7FF), .init(hex: 0xEDE9FE),
                   Theme.pageFill, Theme.pageFill, Theme.pageFill]
        )
        .opacity(dark ? 0.55 : 0.7)
        .frame(height: 440)
        .mask(LinearGradient(colors: [.black, .black.opacity(0.6), .clear], startPoint: .top, endPoint: .bottom))
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

// MARK: - Riquadro del mese

/// Il valore accettato nel mese, il tasso di accettazione e i 6 mesi in
/// colonne. Passando con il puntatore su una colonna si legge il suo valore.
struct MonthHeroCard: View {
    let insights: HomeInsights
    @State private var hovered: Date?

    private static let monthName: Date.FormatStyle = .dateTime.month(.wide).locale(Locale(identifier: "it_IT"))
    private static let monthShort: Date.FormatStyle = .dateTime.month(.abbreviated).locale(Locale(identifier: "it_IT"))

    /// La colonna in evidenza: quella sotto il puntatore, se no il mese in corso.
    private var highlighted: Date? { hovered ?? insights.months.last?.start }

    var body: some View {
        HStack(alignment: .bottom, spacing: 24) {
            VStack(alignment: .leading, spacing: 0) {
                // Su una riga sola: se non c'è spazio, la percentuale lascia il posto al titolo.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) {
                        monthLabel
                        ratePill
                    }
                    monthLabel
                }
                Spacer(minLength: 12)
                RollingNumber(value: insights.acceptedValueThisMonth, format: Format.currencyWhole)
                    .font(.df(size: 40, weight: .bold, relativeTo: .largeTitle))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .foregroundStyle(.white)
                Text(insights.acceptedThisMonth == 0
                     ? "Ancora nessuno questo mese"
                     : Format.count(insights.acceptedThisMonth, "preventivo accettato", "preventivi accettati"))
                    .font(.df(.callout))
                    .foregroundStyle(.white.opacity(0.8))
                    .padding(.top, 2)
            }
            .frame(maxHeight: .infinity, alignment: .topLeading)

            Spacer(minLength: 0)

            chart
                .frame(minWidth: 170, idealWidth: 280, maxWidth: 300, maxHeight: 132)
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: Theme.cardRadius)
                .fill(LinearGradient(colors: [.init(hex: 0x1E40AF), .init(hex: 0x3730A3), .init(hex: 0x6D28D9)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay(alignment: .topTrailing) {
                    Circle().fill(.white.opacity(0.09)).frame(width: 260).offset(x: 80, y: -130)
                }
                .clipShape(RoundedRectangle(cornerRadius: Theme.cardRadius))
                .overlay(RoundedRectangle(cornerRadius: Theme.cardRadius).strokeBorder(.white.opacity(0.14), lineWidth: 0.5))
        }
        .environment(\.colorScheme, .dark) // testo e grafico chiari su fondo blu, in entrambi i temi
    }

    private var monthLabel: some View {
        Label("Accettati a \(Date.now.formatted(Self.monthName))", systemImage: "checkmark.seal.fill")
            .font(.df(.callout).weight(.semibold))
            .foregroundStyle(.white.opacity(0.85))
            .lineLimit(1)
            .fixedSize()
    }

    @ViewBuilder
    private var ratePill: some View {
        if let rate = insights.acceptanceRate {
            Text("\(Int((rate * 100).rounded()))% accettati")
                .font(.df(.caption).weight(.semibold))
                .lineLimit(1)
                .fixedSize()
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(.white.opacity(0.18), in: Capsule())
                .foregroundStyle(.white)
                .help("Accettati sul totale delle risposte degli ultimi 12 mesi")
                .accessibilityLabel("Tasso di accettazione degli ultimi 12 mesi: \(Int((rate * 100).rounded())) per cento")
        }
    }

    private var chart: some View {
        Chart(insights.months) { month in
            BarMark(x: .value("Mese", month.start, unit: .month),
                    y: .value("Accettato", month.accepted),
                    width: .ratio(0.56))
                .foregroundStyle(month.start == highlighted ? Color.white : Color.white.opacity(0.38))
                .clipShape(Capsule())
                .annotation(position: .top, spacing: 4) {
                    if hovered == month.start {
                        Text(Format.compactCurrency(month.accepted))
                            .font(.df(size: 12, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(.white)
                            .fixedSize()
                    }
                }
        }
        .chartXAxis {
            AxisMarks(values: .stride(by: .month)) { value in
                AxisValueLabel {
                    if let date = value.as(Date.self) {
                        Text(date.formatted(Self.monthShort).replacingOccurrences(of: ".", with: "").capitalized)
                            .font(.df(size: 11.5, weight: .semibold))
                            .foregroundStyle(.white.opacity(date == highlighted ? 1 : 0.65))
                    }
                }
            }
        }
        .chartYAxis(.hidden)
        .chartYScale(domain: 0...(max(insights.months.map(\.accepted).max() ?? 1, 1) * 1.18))
        .chartOverlay { proxy in
            GeometryReader { geometry in
                Rectangle().fill(.clear).contentShape(Rectangle())
                    .onContinuousHover { phase in
                        switch phase {
                        case .active(let point):
                            guard let plot = proxy.plotFrame else { return }
                            let x = point.x - geometry[plot].origin.x
                            guard let date: Date = proxy.value(atX: x) else { return }
                            let month = Calendar.current.dateInterval(of: .month, for: date)?.start
                            if month != hovered {
                                withAnimation(Motion.snappy) { hovered = month }
                            }
                        case .ended:
                            withAnimation(Motion.snappy) { hovered = nil }
                        }
                    }
            }
        }
        .accessibilityLabel("Valore accettato negli ultimi 6 mesi")
    }
}

// MARK: - Da seguire

struct FollowUpRow: View {
    let item: HomeInsights.FollowUp
    let open: () -> Void
    @State private var hovering = false

    private var tint: Color { item.isDraft ? .gray : .orange }

    var body: some View {
        Button(action: open) {
            HStack(spacing: 12) {
                Image(systemName: item.isDraft ? "pencil.and.list.clipboard" : "hourglass")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(tint)
                    .frame(width: 32, height: 32)
                    .background(tint.opacity(0.14), in: Circle())
                VStack(alignment: .leading, spacing: 1) {
                    Text(item.quote.title)
                        .font(.df(.body).weight(.medium))
                        .lineLimit(1)
                    Text([item.quote.code, item.quote.clientName ?? "Nessun cliente"].joined(separator: " · "))
                        .font(.df(.caption))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 3) {
                    Text(Format.compactCurrency(item.quote.total))
                        .font(.df(.body).weight(.semibold))
                        .monospacedDigit()
                    Text("\(item.days) gg")
                        .font(.df(size: 11.5, weight: .bold))
                        .monospacedDigit()
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1)
                        .foregroundStyle(tint)
                        .background(tint.opacity(0.14), in: Capsule())
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 7)
            .contentShape(.rect(cornerRadius: 8))
            .background(.primary.opacity(hovering ? 0.05 : 0), in: .rect(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .animation(Motion.snappy, value: hovering)
        .accessibilityLabel("\(item.quote.title), \(Format.compactCurrency(item.quote.total)), \(item.isDraft ? "bozza ferma" : "in attesa") da \(item.days) giorni")
    }
}

// MARK: - Il punto del giorno

/// La sfera dell'assistente: colori del marchio che ruotano piano (un giro in
/// 12 s). Con «Riduci movimento» è ferma.
struct AssistantOrb: View {
    var size: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        SpinningColors(isStill: reduceMotion)
            .clipShape(.circle)
            .overlay {
                Circle().fill(RadialGradient(colors: [.white.opacity(0.75), .clear], center: UnitPoint(x: 0.35, y: 0.3),
                                             startRadius: 0, endRadius: size * 0.55))
            }
            .overlay(Circle().strokeBorder(.white.opacity(0.35), lineWidth: 0.5))
            .background { Circle().fill(Color(hex: 0x7C3AED)).shadow(color: Color(hex: 0x7C3AED).opacity(0.35), radius: size * 0.3) }
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

/// I colori che girano. Li fa girare il sistema (Core Animation), non l'app:
/// disegnarli a ogni fotogramma rallentava tutta la finestra anche da ferma.
private struct SpinningColors: NSViewRepresentable {
    let isStill: Bool

    func makeNSView(context: Context) -> Disc { Disc() }
    func updateNSView(_ view: Disc, context: Context) { view.isStill = isStill }

    final class Disc: NSView {
        private let colors = CAGradientLayer()
        var isStill = false { didSet { if isStill != oldValue { spin() } } }

        init() {
            super.init(frame: .zero)
            wantsLayer = true
            colors.type = .conic
            colors.startPoint = CGPoint(x: 0.5, y: 0.5)
            colors.endPoint = CGPoint(x: 1, y: 0.5)
            colors.colors = [0x38BDF8, 0x6366F1, 0xA855F7, 0xEC4899, 0x38BDF8].map { NSColor(Color(hex: $0)).cgColor }
            layer?.addSublayer(colors)
        }

        required init?(coder: NSCoder) { nil }

        override func layout() {
            super.layout()
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            colors.bounds = CGRect(origin: .zero, size: bounds.size)
            colors.position = CGPoint(x: bounds.midX, y: bounds.midY)
            colors.cornerRadius = bounds.width / 2
            CATransaction.commit()
        }

        // Uscendo dalla finestra il sistema toglie l'animazione: si rimette quando torna.
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            spin()
        }

        private func spin() {
            colors.removeAnimation(forKey: "spin")
            guard !isStill, window != nil else { return }
            let turn = CABasicAnimation(keyPath: "transform.rotation.z")
            turn.fromValue = 0
            turn.toValue = -2 * Double.pi
            turn.duration = 12
            turn.repeatCount = .infinity
            turn.isRemovedOnCompletion = false
            colors.add(turn, forKey: "spin")
        }

        override func hitTest(_ point: NSPoint) -> NSView? { nil }
    }
}

// MARK: - Numeri (senza schede)

/// I quattro numeri rapidi in riga, aperti sulla pagina e divisi da sottili
/// linee verticali, come i dati sotto un titolo di giornale. Ognuno è un
/// pulsante: al passaggio del puntatore si accende un fondo leggero.
struct StatStrip: View {
    struct Item: Identifiable {
        let symbol: String
        let color: Color
        let value: Int
        let label: String
        let detail: String?
        let target: AppSection
        var id: String { label }
    }

    let items: [Item]
    let open: (AppSection) -> Void

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                if index > 0 {
                    Rectangle().fill(Theme.hairline).frame(width: 0.5, height: 44)
                }
                StatCell(item: item) { open(item.target) }
            }
        }
    }
}

private struct StatCell: View {
    let item: StatStrip.Item
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 2) {
                Label(item.label, systemImage: item.symbol)
                    .font(.df(.callout).weight(.medium))
                    .foregroundStyle(.secondary)
                    .labelStyle(StatLabelStyle(color: item.color))
                    .lineLimit(1)
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    RollingNumber(value: Double(item.value)) { Int($0.rounded()).formatted() }
                        .font(.df(size: 30, weight: .bold, relativeTo: .title))
                        .foregroundStyle(.primary)
                    if let detail = item.detail {
                        Text(detail)
                            .font(.df(.callout).weight(.semibold))
                            .foregroundStyle(item.color)
                            .lineLimit(1)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .contentShape(.rect(cornerRadius: 10))
            .background(.primary.opacity(hovering ? 0.05 : 0), in: .rect(cornerRadius: 10))
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .animation(Motion.snappy, value: hovering)
        .padding(.horizontal, 6)
        .help("Apri \(item.target.title)")
        .accessibilityElement(children: .combine)
        .accessibilityHint("Apre \(item.target.title)")
    }
}

/// Simbolo piccolo nel colore del numero (gli stessi colori dei riquadri dell'iPhone).
private struct StatLabelStyle: LabelStyle {
    let color: Color
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 6) {
            configuration.icon
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(color)
            configuration.title
        }
    }
}

// MARK: - Da seguire (elenco aperto)

/// «Da seguire» come elenco sulla pagina, senza scheda intorno: titolo,
/// una linea, le righe divise da linee rientrate, una nota in fondo.
struct FollowUpList: View {
    @Environment(AppModel.self) private var model
    let items: [HomeInsights.FollowUp]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text("Da seguire")
                    .font(.df(.title3).weight(.semibold))
                    .accessibilityAddTraits(.isHeader)
                if !items.isEmpty {
                    Text("\(items.count)")
                        .font(.df(.title3).weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(.tertiary)
                }
                Spacer()
            }
            .padding(.bottom, 8)

            Divider()

            if items.isEmpty {
                Label("Niente da seguire: tutti i preventivi hanno una risposta.", systemImage: "checkmark.circle")
                    .font(.df(.callout))
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 16)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        if index > 0 {
                            // Dentro le righe che sporgono di 8 pt: la linea finisce al bordo del titolo.
                            Divider().padding(.leading, 52).padding(.trailing, 8)
                        }
                        FollowUpRow(item: item) { model.openQuote(item.quote.id) }
                    }
                }
                .padding(.top, 4)
                // Le righe evidenziate sporgono di 8 pt, il testo resta allineato al titolo.
                .padding(.horizontal, -8)
            }

            Text("Inviati senza risposta da più di \(HomeInsights.followUpDays) giorni e bozze ferme da più di \(HomeInsights.staleDraftDays).")
                .font(.df(.caption))
                .foregroundStyle(.tertiary)
                .padding(.top, 10)
        }
    }
}

// MARK: - Il punto del giorno (testo aperto)

/// Il riassunto dell'assistente (sul server `/api/ai/briefing`), scritto
/// direttamente sulla pagina accanto al riquadro del mese, come un breve
/// articolo: sfera, titolo, testo, «Aggiorna».
struct BriefingPanel: View {
    let text: String
    @State private var refreshes = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                AssistantOrb(size: 24)
                Text("Il punto del giorno")
                    .font(.df(.headline))
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Text("Alle 8:00")
                    .font(.df(.caption))
                    .foregroundStyle(.tertiary)
            }
            Text(text)
                .font(.df(size: 16, relativeTo: .body))
                .lineSpacing(4)
                .foregroundStyle(.primary.opacity(0.85))
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
            Spacer(minLength: 0)
            Button {
                refreshes += 1
            } label: {
                Label("Aggiorna", systemImage: "arrow.clockwise")
                    .symbolEffect(.rotate, value: refreshes)
            }
            .buttonStyle(.borderless)
            .font(.df(.callout).weight(.medium))
            .help("Chiedi all'assistente un nuovo riassunto")
        }
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}
