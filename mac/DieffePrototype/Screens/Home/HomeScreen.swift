import SwiftUI

/// La Home (PROGETTO.md §7.2): stessa anima dell'iPhone, impaginata da Mac.
/// Una sola scheda forte (il mese, in blu); il resto è aperto sulla pagina,
/// come un giornale: testo, numeri e un elenco divisi da linee sottili.
/// «Aperti di recente» e l'archivio stanno nella pagina Preventivi.
///
///     Buon pomeriggio, Thomas
///     2 preventivi aspettano risposta · 1 bozza da inviare
///
///     ┌──────── mese (blu) ────────┐   ◉ Il punto del giorno
///     │ 49.610 €        ▂▅▃▇▂█     │   Due preventivi aspettano…
///     └────────────────────────────┘   ↻ Aggiorna
///
///     In attesa │ Bozze │ Clienti │ Cantieri in corso
///     3 117,6 mila € │ 1 │ 24 │ 4
///
///     Da seguire 2
///     ─────────────────────────────────────────────
///     ⧗ Bagno di servizio…                11,6 mila €
///
/// Sotto i 900 pt il punto del giorno va sotto il mese.
struct HomeScreen: View {
    @Environment(AppModel.self) private var model
    @State private var width: CGFloat = 1000
    @State private var numbersRevealed = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var insights: HomeInsights { HomeInsights(model.quotes) }
    private var isWide: Bool { width >= 900 }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                greeting
                    .padding(.bottom, 24)
                overview
                    .padding(.bottom, 28)
                StatStrip(items: stats) { model.select($0) }
                    .padding(.horizontal, -18) // il testo dei numeri si allinea al bordo del mese
                    .padding(.bottom, 32)
                FollowUpList(items: insights.followUps)
            }
            .padding(.horizontal, 32)
            .padding(.top, 20)
            .padding(.bottom, 40)
            .frame(maxWidth: 1180)
            .frame(maxWidth: .infinity)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            .pageEntrance()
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

    /// Una frase con quello che conta oggi, dalle stesse cifre dei numeri sotto.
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

    // MARK: Mese e punto del giorno

    @ViewBuilder
    private var overview: some View {
        if isWide {
            HStack(alignment: .top, spacing: 32) {
                MonthHeroCard(insights: insights)
                    .frame(maxWidth: .infinity)
                    .layoutPriority(1)
                BriefingPanel(briefing: model.store.briefing)
                    .frame(width: min(400, width * 0.36))
            }
            .frame(height: 212)
        } else {
            VStack(alignment: .leading, spacing: 24) {
                MonthHeroCard(insights: insights).frame(height: 212)
                BriefingPanel(briefing: model.store.briefing)
            }
        }
    }

    // MARK: Numeri

    private var stats: [StatStrip.Item] {
        let staleDrafts = insights.followUps.filter(\.isDraft).count
        return [
            .init(symbol: "paperplane.fill", color: Color(hex: 0x2563EB), value: insights.pending, label: "In attesa",
                  detail: insights.pendingValue > 0 ? Format.compactCurrency(insights.pendingValue) : nil,
                  target: .preventivi),
            .init(symbol: "pencil", color: Color(hex: 0x71717A), value: insights.drafts, label: "Bozze",
                  detail: staleDrafts > 0 ? "\(staleDrafts) ferme" : nil, target: .preventivi),
            .init(symbol: "person.2.fill", color: Color(hex: 0x7C3AED), value: model.store.clients.count,
                  label: "Clienti", detail: nil, target: .clienti),
            .init(symbol: "hammer.fill", color: Color(hex: 0xEA580C), value: model.store.siteEntries.filter(\.isActive).count,
                  label: "Cantieri in corso", detail: nil, target: .cantieri),
        ]
    }
}
