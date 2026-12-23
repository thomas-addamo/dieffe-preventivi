import Foundation

/// Una voce già scritta in un preventivo: si ritrova mentre se ne scrive un'altra.
/// Niente da tenere in ordine: sono i preventivi stessi.
struct PastItem: Identifiable, Hashable, Sendable {
    let id, quoteID, code: String
    let client: String?
    let date: Date
    /// Con i formati, com'era scritta.
    let description: String
    /// Senza formati, su una riga.
    let text: String
    let unit: String
    let price: Double
    /// In quanti preventivi c'è, uguale e allo stesso prezzo.
    var count = 1
    /// Senza accenti e maiuscole, per cercare.
    let key: String

    init(id: String, description: String, unit: String, price: Double, quote: QuoteSummary) {
        self.id = id
        self.description = description
        self.unit = unit
        self.price = price
        quoteID = quote.id
        code = quote.code
        client = quote.clientName
        date = quote.createdAt
        text = RichText.plain(description).split(whereSeparator: \.isWhitespace).joined(separator: " ")
        key = PlainText.make(text)
    }

    /// «Rossi · PRV-2026-014 · 12 mar 2026»
    var origin: String {
        ([client, code, Format.date(date)].compactMap(\.self) + (count > 1 ? ["in \(count) preventivi"] : [])).joined(separator: " · ")
    }

    static func all(in detail: EditorQuote, _ quote: QuoteSummary) -> [PastItem] {
        detail.sections.flatMap(\.items).compactMap { item in
            let new = PastItem(id: item.id, description: item.description, unit: item.unit, price: item.unitPrice, quote: quote)
            return new.text.count > 2 ? new : nil
        }
    }
}

/// Testo da confrontare: senza accenti, maiuscole e spazi ai lati.
enum PlainText {
    static func make(_ text: String) -> String {
        text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "it_IT"))
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func words(_ text: String) -> [String] { make(text).split { !$0.isLetter && !$0.isNumber }.map(String.init) }
}

extension DataStore {
    /// Tutte le voci dei preventivi, dalle più recenti, senza ripetere quelle uguali.
    var pastItems: [PastItem] {
        let list = quotes.sorted { $0.createdAt > $1.createdAt }
        var places: [String: Int] = [:], result: [PastItem] = []
        for item in isLive ? Shelf.shared.pastItems(list) : SamplePast.items(list) {
            let same = "\(item.key)|\(item.unit)|\(item.price)"
            if let place = places[same] {
                if result[place].quoteID != item.quoteID { result[place].count += 1 }
            } else {
                places[same] = result.count
                result.append(item)
            }
        }
        return result
    }
}

extension [PastItem] {
    /// Tutte le parole cercate, nella voce, nel cliente o nel codice.
    func matching(_ search: String) -> [PastItem] {
        let words = PlainText.words(search)
        guard !words.isEmpty else { return self }
        return filter { item in
            let place = PlainText.make("\(item.client ?? "") \(item.code)")
            return words.allSatisfy { item.key.contains($0) || place.contains($0) }
        }
    }

    /// Le più simili a quello che si sta scrivendo.
    func similar(to text: String, limit: Int) -> [PastItem] {
        let typed = PlainText.make(text), words = Set(PlainText.words(text).filter { $0.count > 2 && !Self.skipped.contains($0) })
        guard !words.isEmpty else { return [] }
        let scored = compactMap { item -> (item: PastItem, score: Int)? in
            let score = words.count { item.key.contains($0) }
            return score > 0 && item.key != typed ? (item, score) : nil
        }
        // Chi ha solo una parola in comune su tante non somiglia davvero.
        let best = scored.map(\.score).max() ?? 0
        return scored.filter { $0.score * 2 >= best }
            .sorted { ($0.score, $0.item.count, $0.item.date) > ($1.score, $1.item.count, $1.item.date) }
            .prefix(limit).map(\.item)
    }

    private static var skipped: Set<String> { ["con", "del", "della", "dei", "delle", "dal", "dalla", "per", "sul", "sulla", "alla", "gli", "una", "uno"] }
}

/// Le voci della dimostrazione.
enum SamplePast {
    private static let all: [(String, String, String, Double, Double)] = [
        ("q7", "Posa di gres effetto legno 20x120, colla e fughe comprese", "mq", 47, 120),
        ("q11", "Posa di gres porcellanato 60x60 in tutto l'appartamento", "mq", 44, 86),
        ("q14", "Posa di gres porcellanato antiscivolo, bagno e lavanderia", "mq", 46, 22),
        ("q5", "Cappotto termico in EPS da 12 cm con rasatura armata", "mq", 92, 240),
        ("q2", "Cappotto termico sul lato nord, EPS da 10 cm", "mq", 84, 310),
        ("q9", "Tinteggiatura del vano scala, due mani lavabili", "mq", 9.2, 380),
        ("q11", "Tinteggiatura di pareti e soffitti con idropittura", "mq", 8, 290),
        ("q8", "Punto luce o presa con placca bianca", "n°", 82, 64),
        ("q3", "Demolizione di tramezzo tra cucina e soggiorno", "mq", 30, 14),
        ("q6", "Impermeabilizzazione del terrazzo con doppia guaina", "mq", 36, 78),
        ("q10", "Montaggio di piatto doccia filo pavimento", "n°", 340, 1),
        ("q12", "Caldaia a condensazione da 24 kW, con lavaggio dell'impianto", "n°", 2_600, 1),
        ("q16", "Massetto in sabbia e cemento, spessore 6 cm", "mq", 24, 850),
        ("q11", "Massetto sabbia e cemento per nuovi pavimenti", "mq", 27, 86),
    ]

    static func items(_ quotes: [QuoteSummary]) -> [PastItem] {
        quotes.flatMap { quote in
            all.enumerated().filter { $1.0 == quote.id }.map { index, row in
                PastItem(id: "past-\(index)", description: row.1, unit: row.2, price: row.3, quote: quote)
            }
        }
    }
}
