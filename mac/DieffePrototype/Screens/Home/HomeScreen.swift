import SwiftUI

/// La Home (PROGETTO.md §7.2): stessa anima dell'iPhone (riquadro del mese,
/// riquadri rapidi, «Da seguire», aperti di recente), impaginata da Mac.
/// L'archivio dei preventivi non è qui: sul Mac ha la sua voce nella barra.
///
///     Buongiorno, Thomas
///     ┌──────── mese (blu) ────────┐ ┌ In attesa ┐ ┌ Bozze ───┐
///     │ 49.590 €        ▂▅▃▇▂█     │ ├ Clienti ──┤ ├ Cantieri ┤
///     └────────────────────────────┘ └───────────┘ └──────────┘
///     ┌──────── Da seguire ────────┐ ┌──── Il punto del giorno ┐
///     └────────────────────────────┘ └─────────────────────────┘
///     Aperti di recente  ▸ schede che scorrono
///
/// Sotto i 900 pt i riquadri rapidi vanno in riga sotto il mese, e «Da seguire»
/// e «Il punto del giorno» uno sotto l'altro.
struct HomeScreen: View {
    @Environment(AppModel.self) private var model
    @State private var width: CGFloat = 1000
    @State private var numbersRevealed = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var insights: HomeInsights { HomeInsights(model.quotes) }
    private var isWide: Bool { width >= 900 }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                greeting
                overview
                details
                recents
            }
            .padding(.horizontal, 28)
            .padding(.top, 20)
            .padding(.bottom, 32)
            .frame(maxWidth: 1240)
            .frame(maxWidth: .infinity)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        }
        .environment(\.homeNumbersRevealed, numbersRevealed)
        .task {
            // Le cifre partono da zero e rotolano subito dopo l'entrata della pagina.
            if !reduceMotion { try? await Task.sleep(for: .milliseconds(180)) }
            numbersRevealed = true
        }
        .scrollEdgeEffectStyle(.soft, for: .top)
        .background(alignment: .top) { HomeBackground() }
    }

    // MARK: Saluto

    private var greeting: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("\(Self.salutation()), \(model.userName.split(separator: " ").first.map(String.init) ?? "")")
                .font(.dfSerif(size: 30, weight: .semibold, relativeTo: .largeTitle))
            Text(summary)
                .font(.df(.body))
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    /// Una frase con quello che conta oggi, dalle stesse cifre dei riquadri.
    private var summary: String {
        let waiting = insights.followUps.filter { !$0.isDraft }.count
        var parts: [String] = []
        if waiting > 0 { parts.append(Format.count(waiting, "preventivo aspetta risposta", "preventivi aspettano risposta")) }
        if insights.drafts > 0 { parts.append(Format.count(insights.drafts, "bozza da inviare", "bozze da inviare")) }
        return parts.isEmpty ? "Tutto in ordine: niente da seguire oggi." : parts.joined(separator: " · ")
    }

    static func salutation(at date: Date = .now) -> String {
        switch Calendar.current.component(.hour, from: date) {
        case 5..<13: "Buongiorno"
        case 13..<18: "Buon pomeriggio"
        default: "Buonasera"
        }
    }

    // MARK: Mese e riquadri rapidi

    @ViewBuilder
    private var overview: some View {
        if isWide {
            HStack(alignment: .top, spacing: Theme.cardSpacing) {
                MonthHeroCard(insights: insights)
                    .frame(maxWidth: .infinity)
                    .layoutPriority(1)
                kpiGrid(columns: 2)
                    .frame(width: min(440, width * 0.4))
            }
            .frame(height: 212)
        } else {
            VStack(spacing: Theme.cardSpacing) {
                MonthHeroCard(insights: insights).frame(height: 212)
                kpiGrid(columns: 4)
            }
        }
    }

    private func kpiGrid(columns: Int) -> some View {
        let tiles: [KPITile.Item] = [
            .init(symbol: "paperplane.fill", colors: [.init(hex: 0x38BDF8), .init(hex: 0x2563EB)],
                  value: insights.pending, label: "In attesa",
                  detail: insights.pendingValue > 0 ? Format.compactCurrency(insights.pendingValue) : nil,
                  target: .preventivi),
            .init(symbol: "pencil", colors: [.init(hex: 0xA3A3A3), .init(hex: 0x52525B)],
                  value: insights.drafts, label: "Bozze",
                  detail: {
                      let stale = insights.followUps.filter(\.isDraft).count
                      return stale > 0 ? "\(stale) ferme" : nil
                  }(),
                  target: .preventivi),
            .init(symbol: "person.2.fill", colors: [.init(hex: 0xC084FC), .init(hex: 0x7C3AED)],
                  value: SampleData.clientsCount, label: "Clienti", detail: nil, target: .clienti),
            .init(symbol: "hammer.fill", colors: [.init(hex: 0xFDBA74), .init(hex: 0xEA580C)],
                  value: SampleData.activeSites, label: "Cantieri in corso", detail: nil, target: .cantieri),
        ]
        return Grid(horizontalSpacing: Theme.cardSpacing, verticalSpacing: Theme.cardSpacing) {
            ForEach(0..<(tiles.count / columns), id: \.self) { row in
                GridRow {
                    ForEach(tiles[(row * columns)..<((row + 1) * columns)]) { tile in
                        KPITile(item: tile) { model.select(tile.target) }
                    }
                }
            }
        }
    }

    // MARK: Da seguire e il punto del giorno

    @ViewBuilder
    private var details: some View {
        if isWide {
            HStack(alignment: .top, spacing: Theme.cardSpacing) {
                FollowUpCard(items: insights.followUps).frame(maxWidth: .infinity)
                BriefingCard(text: SampleData.briefing).frame(width: min(440, width * 0.4))
            }
        } else {
            VStack(spacing: Theme.cardSpacing) {
                FollowUpCard(items: insights.followUps)
                BriefingCard(text: SampleData.briefing)
            }
        }
    }

    // MARK: Aperti di recente

    @ViewBuilder
    private var recents: some View {
        let quotes = model.recentQuotes
        if !quotes.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline) {
                    Text("Aperti di recente")
                        .font(.df(.title3).weight(.semibold))
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    Button("Tutti i preventivi") { model.select(.preventivi) }
                        .buttonStyle(.link)
                        .font(.df(.callout))
                }
                ScrollView(.horizontal) {
                    HStack(spacing: Theme.cardSpacing) {
                        ForEach(quotes) { quote in
                            RecentQuoteCard(quote: quote) { model.openQuote(quote.id) }
                        }
                    }
                    // Spazio per il sollevamento al passaggio del puntatore.
                    .padding(.vertical, 4)
                }
                .scrollIndicators(.never)
                .scrollClipDisabled()
            }
        }
    }
}
