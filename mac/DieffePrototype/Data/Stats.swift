import Foundation

/// I periodi della pagina Statistiche, gli stessi di oggi (contano i giorni dalla creazione).
enum StatsPeriod: String, CaseIterable, Hashable {
    case month = "30 giorni", quarter = "3 mesi", half = "6 mesi", year = "12 mesi", all = "Tutto"

    var days: Int? {
        switch self {
        case .month: 30
        case .quarter: 90
        case .half: 180
        case .year: 365
        case .all: nil
        }
    }

    var caption: String { self == .all ? "da sempre" : "negli ultimi \(rawValue)" }
}

/// I numeri della pagina, con le regole del sito (`StatisticheClient.tsx`): lavori
/// extra compresi, importi scontati e IVA esclusa. Il periodo vale per cifre, stati
/// e classifiche; i due grafici guardano sempre gli ultimi 12 mesi.
struct Stats {
    struct Month: Identifiable {
        let start: Date
        /// Creati nel mese, per stato (gli archiviati non si contano, come oggi).
        let counts: [QuoteStatus: Int]
        /// Accettati nel mese: vale la data dell'ultima modifica.
        let accepted: Double
        var id: Date { start }
        var total: Int { counts.values.reduce(0, +) }
    }

    struct Rank: Identifiable {
        let name: String
        let value: Double
        var id: String { name }
    }

    static let charted: [QuoteStatus] = [.accepted, .sent, .draft, .rejected]

    let total: Int
    let accepted: Int
    let acceptedValue: Double
    /// Inviati, accettati e rifiutati: quelli arrivati al cliente.
    let delivered: Int
    let average: Double
    let thisMonth: Int
    /// Differenza in percentuale; nil se il mese scorso non ce n'erano.
    let monthChange: Double?
    let months: [Month]
    let states: [(status: QuoteStatus, count: Int)]
    let clients: [Rank]
    let users: [Rank]

    var conversion: Double? { delivered == 0 ? nil : Double(accepted) / Double(delivered) * 100 }

    init(_ quotes: [QuoteSummary], period: StatsPeriod, now: Date = .now, calendar: Calendar = .current) {
        let cutoff = period.days.flatMap { calendar.date(byAdding: .day, value: -$0, to: now) }
        let shown = cutoff.map { cutoff in quotes.filter { $0.createdAt >= cutoff } } ?? quotes
        let won = shown.filter { $0.status == .accepted }
        total = shown.count
        accepted = won.count
        acceptedValue = won.reduce(0) { $0 + $1.total }
        delivered = shown.count { [.sent, .accepted, .rejected].contains($0.status) }
        average = shown.isEmpty ? 0 : shown.reduce(0) { $0 + $1.total } / Double(shown.count)

        let monthStart = calendar.dateInterval(of: .month, for: now)?.start ?? now
        let lastStart = calendar.date(byAdding: .month, value: -1, to: monthStart) ?? monthStart
        thisMonth = quotes.count { $0.createdAt >= monthStart }
        let last = quotes.count { $0.createdAt >= lastStart && $0.createdAt < monthStart }
        monthChange = last == 0 ? nil : Double(thisMonth - last) / Double(last) * 100

        months = (0..<12).reversed().compactMap { back in
            guard let start = calendar.date(byAdding: .month, value: -back, to: monthStart),
                  let end = calendar.date(byAdding: .month, value: 1, to: start) else { return nil }
            let created = quotes.filter { $0.createdAt >= start && $0.createdAt < end && $0.status != .archived }
            let value = quotes.filter { $0.status == .accepted && $0.updatedAt >= start && $0.updatedAt < end }.reduce(0) { $0 + $1.total }
            return Month(start: start, counts: Dictionary(grouping: created, by: \.status).mapValues(\.count), accepted: value)
        }
        states = QuoteStatus.allCases.compactMap { status in
            let count = shown.count { $0.status == status }
            return count == 0 ? nil : (status, count)
        }
        func top(_ groups: [String: Double]) -> [Rank] {
            Array(groups.map { Rank(name: $0.key, value: $0.value) }
                .sorted { ($0.value, $1.name) > ($1.value, $0.name) }.prefix(5))
        }
        clients = top(Dictionary(grouping: won.filter { $0.clientName != nil }) { $0.clientName! }.mapValues { $0.reduce(0) { $0 + $1.total } })
        users = top(Dictionary(grouping: shown, by: \.authorName).mapValues { Double($0.count) })
    }
}

extension SampleData {
    /// Mesi passati inventati, solo per i grafici: negli elenchi non compaiono.
    static let statsHistory: [QuoteSummary] = {
        let clients = ["Condominio Le Querce", "Villa Ferri", "Marco Rossi", "Studio Marini", "Logistica Est", "Anna Galli", "Famiglia Bianchi"]
        let authors = ["Thomas", "Davide", "Thomas", "Elena"]
        let values: [Double] = [18_400, 7_250, 32_900, 12_100, 5_600, 24_300, 9_870, 41_200, 15_750]
        let states: [QuoteStatus] = [.accepted, .accepted, .rejected, .accepted, .sent, .archived, .accepted, .rejected]
        // Quanti preventivi in ogni mese, da 5 mesi fa indietro fino a 17.
        let perMonth = [3, 1, 2, 4, 5, 3, 4, 2, 1, 3, 2, 3, 2]
        let calendar = Calendar.current
        var list: [QuoteSummary] = []
        for (index, count) in perMonth.enumerated() {
            for n in 0..<count {
                let i = list.count
                let created = calendar.date(byAdding: .day, value: -(165 + index * 30 + n * 6), to: .now) ?? .now
                list.append(QuoteSummary(id: "storico\(i)", code: "P-2025-\(i)", title: "Preventivo passato", status: states[(i * 3 + index) % states.count],
                                         createdAt: created, updatedAt: created.addingTimeInterval(86_400 * 9), clientName: clients[(i * 5) % clients.count],
                                         authorName: authors[i % authors.count], total: values[(i * 4) % values.count]))
            }
        }
        return list
    }()
}
