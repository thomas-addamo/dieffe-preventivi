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

// MARK: - Comportamento comune delle schede

/// Scheda cliccabile: al passaggio del puntatore si solleva di 1 pt e il bordo
/// si fa più scuro; alla pressione si stringe appena. Molla `snappy`.
/// Con «Riduci movimento» resta ferma e cambia solo il bordo.
struct CardButtonStyle: ButtonStyle {
    var radius: CGFloat = Theme.cardRadius

    func makeBody(configuration: Configuration) -> some View {
        CardButtonBody(configuration: configuration, radius: radius)
    }
}

private struct CardButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let radius: CGFloat
    @State private var hovering = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let lift = hovering && !reduceMotion
        configuration.label
            .overlay {
                RoundedRectangle(cornerRadius: radius)
                    .strokeBorder(.primary.opacity(hovering ? 0.14 : 0), lineWidth: 0.5)
            }
            .shadow(color: .black.opacity(lift ? 0.08 : 0), radius: 10, y: 4)
            .offset(y: lift ? -1 : 0)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.985 : 1)
            .onHover { hovering = $0 }
            .animation(Motion.resolve(Motion.snappy, reduceMotion: reduceMotion), value: hovering)
            .animation(Motion.resolve(Motion.snappy, reduceMotion: reduceMotion), value: configuration.isPressed)
    }
}

/// Una cifra che all'apertura della Home «rotola» da zero al suo valore
/// (`numericText`, come nell'app Borsa) e poi segue ogni cambiamento.
/// Il «via» lo dà la Home una volta sola (`homeNumbersRevealed`): se la
/// scheda viene ricreata, per esempio stringendo la finestra, non riparte da zero.
struct RollingNumber: View {
    let value: Double
    let format: (Double) -> String
    @Environment(\.homeNumbersRevealed) private var revealed
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let current = revealed ? value : 0
        Text(format(current))
            .monospacedDigit()
            .contentTransition(.numericText(value: current))
            .animation(Motion.resolve(Motion.number, reduceMotion: reduceMotion), value: current)
            .accessibilityLabel(format(value))
    }
}

extension EnvironmentValues {
    /// Falso per un attimo all'apertura della Home, poi vero: le cifre rotolano.
    @Entry var homeNumbersRevealed = true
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
                            .font(.df(size: 11, weight: .semibold))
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
                            .font(.df(size: 10.5, weight: .semibold))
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

// MARK: - Riquadri rapidi

struct KPITile: View {
    struct Item: Identifiable {
        let symbol: String
        let colors: [Color]
        let value: Int
        let label: String
        let detail: String?
        let target: AppSection
        var id: String { label }
    }

    let item: Item
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top) {
                    Image(systemName: item.symbol)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 28, height: 28)
                        .background(LinearGradient(colors: item.colors, startPoint: .topLeading, endPoint: .bottomTrailing),
                                    in: Circle())
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.tertiary)
                }
                Spacer(minLength: 8)
                RollingNumber(value: Double(item.value)) { Int($0.rounded()).formatted() }
                    .font(.df(size: 24, weight: .bold, relativeTo: .title))
                    .foregroundStyle(.primary)
                HStack(spacing: 6) {
                    Text(item.label)
                        .font(.df(.callout).weight(.medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    if let detail = item.detail {
                        Text(detail)
                            .font(.df(.caption).weight(.semibold))
                            .foregroundStyle(item.colors.last ?? .secondary)
                            .lineLimit(1)
                    }
                }
                .minimumScaleFactor(0.85)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .card()
            .contentShape(.rect(cornerRadius: Theme.cardRadius))
        }
        .buttonStyle(CardButtonStyle())
        .help("Apri \(item.target.title)")
        .accessibilityElement(children: .combine)
        .accessibilityHint("Apre \(item.target.title)")
    }
}

// MARK: - Da seguire

struct FollowUpCard: View {
    @Environment(AppModel.self) private var model
    let items: [HomeInsights.FollowUp]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Label("Da seguire", systemImage: "bell.and.waves.left.and.right")
                    .font(.df(.headline))
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                if !items.isEmpty {
                    Text("\(items.count)")
                        .font(.df(.callout).weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }

            if items.isEmpty {
                Label("Niente da seguire: tutti i preventivi hanno una risposta.", systemImage: "checkmark.circle")
                    .font(.df(.callout))
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 18)
                    .frame(maxWidth: .infinity)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        if index > 0 {
                            Divider().padding(.leading, 52)
                        }
                        FollowUpRow(item: item) { model.openQuote(item.quote.id) }
                    }
                }
                // Le righe evidenziate sporgono di 8 pt, il testo resta allineato al titolo.
                .padding(.horizontal, -8)
            }

            Spacer(minLength: 0)

            Text("Inviati senza risposta da più di \(HomeInsights.followUpDays) giorni e bozze ferme da più di \(HomeInsights.staleDraftDays).")
                .font(.df(.caption))
                .foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .card(padding: 16)
    }
}

private struct FollowUpRow: View {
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
                        .font(.df(size: 10.5, weight: .bold))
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

/// Il riassunto dell'assistente (sul server `/api/ai/briefing`), con la sfera
/// che gira piano come quella dell'iPhone. «Aggiorna» la fa ripartire.
struct BriefingCard: View {
    let text: String
    @State private var refreshes = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                AssistantOrb(size: 26)
                Text("Il punto del giorno")
                    .font(.df(.headline))
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Text("Alle 8:00")
                    .font(.df(.caption))
                    .foregroundStyle(.tertiary)
            }
            Text(text)
                .font(.df(.body))
                .lineSpacing(3)
                .foregroundStyle(.primary.opacity(0.88))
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
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .card(padding: 16)
        .background(alignment: .topTrailing) {
            // Un alone viola dietro la sfera: lega la scheda al riquadro del mese.
            RadialGradient(colors: [Color(hex: 0x7C3AED).opacity(0.10), .clear], center: .topLeading,
                           startRadius: 0, endRadius: 260)
                .clipShape(.rect(cornerRadius: Theme.cardRadius))
                .allowsHitTesting(false)
        }
    }
}

/// La sfera dell'assistente: colori del marchio che ruotano piano (un giro in
/// 12 s). Con «Riduci movimento» è ferma.
struct AssistantOrb: View {
    var size: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { context in
            let angle = reduceMotion ? 0 : context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 12) / 12 * 360
            Circle()
                .fill(AngularGradient(colors: [.init(hex: 0x38BDF8), .init(hex: 0x6366F1), .init(hex: 0xA855F7),
                                               .init(hex: 0xEC4899), .init(hex: 0x38BDF8)],
                                      center: .center, angle: .degrees(angle)))
                .overlay {
                    Circle().fill(RadialGradient(colors: [.white.opacity(0.75), .clear], center: UnitPoint(x: 0.35, y: 0.3),
                                                 startRadius: 0, endRadius: size * 0.55))
                }
                .overlay(Circle().strokeBorder(.white.opacity(0.35), lineWidth: 0.5))
                .shadow(color: Color(hex: 0x7C3AED).opacity(0.35), radius: size * 0.3)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

// MARK: - Aperti di recente

struct RecentQuoteCard: View {
    @Environment(AppModel.self) private var model
    let quote: QuoteSummary
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: quote.status.symbol)
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(quote.status.color)
                    Text(quote.code)
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 2)
                    Text(quote.status.label)
                        .font(.df(.caption).weight(.medium))
                        .foregroundStyle(quote.status.color)
                }
                Text(quote.title)
                    .font(.df(.body).weight(.semibold))
                    .lineLimit(2, reservesSpace: true)
                    .multilineTextAlignment(.leading)
                HStack {
                    Text(quote.clientName ?? "Nessun cliente")
                        .font(.df(.caption))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Text(Format.compactCurrency(quote.total))
                        .font(.df(.callout).weight(.bold))
                        .monospacedDigit()
                }
            }
            .frame(width: 228, alignment: .leading)
            .padding(14)
            .background {
                RoundedRectangle(cornerRadius: Theme.cardRadius)
                    .fill(Theme.cardFill)
                    .overlay(alignment: .top) {
                        LinearGradient(colors: [quote.status.color.opacity(0.16), .clear], startPoint: .top, endPoint: .bottom)
                            .frame(height: 46)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: Theme.cardRadius))
                    .overlay(RoundedRectangle(cornerRadius: Theme.cardRadius).strokeBorder(Theme.hairline, lineWidth: 0.5))
            }
            .contentShape(.rect(cornerRadius: Theme.cardRadius))
        }
        .buttonStyle(CardButtonStyle())
        .help("\(quote.code) · \(quote.title)")
        .contextMenu {
            Button("Apri", systemImage: "doc.text") { open() }
            Button("Copia codice", systemImage: "doc.on.doc") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(quote.code, forType: .string)
            }
            Divider()
            Button("Rimuovi dai recenti", systemImage: "minus.circle") { model.removeFromRecents(quote.id) }
        }
        .accessibilityLabel("\(quote.title), \(quote.status.label), \(quote.clientName ?? "nessun cliente"), \(Format.compactCurrency(quote.total))")
    }
}
