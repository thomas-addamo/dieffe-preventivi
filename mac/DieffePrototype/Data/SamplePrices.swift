import Foundation

/// Listino finto della dimostrazione: voci e prezzi inventati.
enum SamplePrices {
    static let all: [PriceItem] = DataStore.catalogued(raw.enumerated().map { index, line in
        PriceItem(id: "l\(index + 1)", description: line.text, unit: line.unit, price: line.price,
                  category: line.category, subcategory: line.sub, notes: line.notes, isActive: line.active,
                  isPinned: line.pinned, source: line.learned ? .learned : .manual,
                  createdAt: day(max(line.created, line.used ?? 0)), lastUsedAt: line.used.map(day), usageCount: line.count)
    })

    /// Il riordino di stanotte, alle 3.
    static let report = TidyReport(
        date: Calendar.current.date(bySettingHour: 3, minute: 0, second: 0, of: .now).map { $0 < .now ? $0 : $0.addingTimeInterval(-86_400) } ?? .now,
        merged: [.init(kept: "Posa di battiscopa in legno o gres", removed: ["Posa battiscopa legno", "Battiscopa, sola posa"])],
        deleted: ["Nolo di montacarichi esterno"], categorized: 3, total: raw.count)

    private static func day(_ offset: Int) -> Date { Calendar.current.date(byAdding: .day, value: -offset, to: .now) ?? .now }

    private struct Line {
        let category, text, unit: String
        let sub: String?
        let price: Double
        let used: Int?, count: Int
        var pinned = false, active = true, learned = false, created = 200
        var notes: String?

        init(_ category: String, _ sub: String?, _ text: String, _ unit: String, _ price: Double, used: Int?, _ count: Int,
             pinned: Bool = false, active: Bool = true, learned: Bool = false, created: Int = 200, notes: String? = nil) {
            (self.category, self.sub, self.text, self.unit, self.price) = (category, sub, text, unit, price)
            (self.used, self.count, self.pinned, self.active, self.learned) = (used, count, pinned, active, learned)
            (self.created, self.notes) = (created, notes)
        }
    }

    private static let raw: [Line] = [
        .init("Cantiere e sicurezza", nil, "Allestimento del cantiere, protezioni e pulizia finale", "a corpo", 650, used: 1, 14, pinned: true),
        .init("Cantiere e sicurezza", "Ponteggi", "Ponteggio a telai prefabbricati, montaggio e smontaggio", "mq", 16, used: 9, 4),
        .init("Cantiere e sicurezza", "Ponteggi", "Trabattello su ruote fino a 6 metri", "vs.carico", 45, used: 74, 2),
        .init("Demolizioni e rimozioni", "Pavimenti e rivestimenti", "Demolizione di pavimento e rivestimento, con trasporto in discarica", "mq", 32, used: 0, 11, pinned: true),
        .init("Demolizioni e rimozioni", "Pavimenti e rivestimenti", "Rimozione di parquet incollato", "mq", 18, used: 61, 3),
        .init("Demolizioni e rimozioni", "Murature", "Demolizione di tramezzo in laterizio fino a 12 cm", "mq", 28, used: 4, 8),
        .init("Demolizioni e rimozioni", "Murature", "Taglio a forza per nuova apertura, con architrave", "n°", 480, used: 40, 3),
        .init("Demolizioni e rimozioni", nil, "Rimozione di sanitari e rubinetteria", "a corpo", 280, used: 0, 6),
        .init("Strutture e murature", "Tramezzi", "Tramezzo in laterizio forato da 8 cm", "mq", 42, used: 26, 5),
        .init("Strutture e murature", "Tramezzi", "Tramezzo in blocchi di calcestruzzo cellulare da 10 cm", "mq", 48, used: 112, 2, learned: true),
        .init("Massetti e sottofondi", nil, "Massetto sabbia e cemento, spessore 5 cm", "mq", 26, used: 3, 9),
        .init("Massetti e sottofondi", nil, "Massetto alleggerito per passaggio impianti, spessore 8 cm", "mq", 29, used: 40, 4),
        .init("Massetti e sottofondi", nil, "Rasatura autolivellante fino a 5 mm", "mq", 14.5, used: nil, 0, created: 45),
        .init("Intonaci e rasature", nil, "Intonaco civile per interni, a due mani", "mq", 24, used: 4, 7),
        .init("Intonaci e rasature", nil, "Rasatura armata con rete, a due mani", "mq", 19, used: 6, 4),
        .init("Cartongesso e controsoffitti", "Pareti", "Tramezzo in cartongesso a doppia lastra con isolante", "mq", 58, used: 0, 8),
        .init("Cartongesso e controsoffitti", "Controsoffitti", "Controsoffitto in cartongesso su orditura metallica", "mq", 46, used: 18, 6),
        .init("Cartongesso e controsoffitti", "Controsoffitti", "Nicchia o veletta in cartongesso per luci LED", "ml", 38, used: 0, 3, learned: true),
        .init("Isolamenti e cappotto", "Cappotto", "Cappotto termico in EPS da 12 cm, finito con intonachino", "mq", 88, used: 6, 3),
        .init("Isolamenti e cappotto", "Cappotto", "Cappotto termico in lana di roccia da 14 cm, finito con intonachino", "mq", 112, used: 210, 1, created: 400),
        .init("Impermeabilizzazioni", nil, "Impermeabilizzazione di terrazzo con guaina bituminosa doppio strato", "mq", 34, used: 8, 3),
        .init("Impermeabilizzazioni", nil, "Impermeabilizzazione del piatto doccia con membrana liquida", "mq", 28, used: 0, 6),
        .init("Pavimenti", "Gres e ceramica", "Posa di gres porcellanato con colla e fughe", "mq", 45, used: 0, 12, pinned: true, notes: "Fino a 60x60. Per i grandi formati usare l'altra voce."),
        .init("Pavimenti", "Gres e ceramica", "Posa di gres in grande formato 60x120, con livellatori", "mq", 58, used: 12, 5),
        .init("Pavimenti", "Gres e ceramica", "Gres porcellanato, posa con colla e fughe", "mq", 43, used: 0, 1, learned: true, created: 0),
        .init("Pavimenti", "Legno", "Posa di parquet prefinito incollato", "mq", 32, used: 33, 4),
        .init("Pavimenti", "Legno", "Lamatura e verniciatura di parquet esistente", "mq", 27, used: 342, 1, created: 500),
        .init("Pavimenti", "Battiscopa", "Posa di battiscopa in legno o gres", "ml", 9, used: 0, 9),
        .init("Rivestimenti", nil, "Posa di rivestimento ceramico in bagno o cucina", "mq", 42, used: 0, 9),
        .init("Rivestimenti", nil, "Posa di mosaico su rete", "mq", 68, used: nil, 0, created: 120),
        .init("Tinteggiature e decorazioni", nil, "Tinteggiatura con idropittura traspirante, due mani", "mq", 8.5, used: 0, 13),
        .init("Tinteggiature e decorazioni", nil, "Verniciatura di porte e termosifoni a smalto", "n°", 75, used: 26, 3),
        .init("Tinteggiature e decorazioni", nil, "Stucco veneziano, tre mani con cera", "mq", 62, used: 300, 1, active: false, created: 700),
        .init("Serramenti e infissi", nil, "Posa di porta interna con controtelaio", "n°", 190, used: 40, 5),
        .init("Serramenti e infissi", nil, "Smontaggio e posa di finestra in PVC, con sigillatura", "n°", 230, used: 6, 3),
        .init("Impianto idraulico", nil, "Punto acqua completo di adduzione e scarico", "n°", 180, used: 0, 10, pinned: true),
        .init("Impianto idraulico", nil, "Colonna di scarico in polipropilene silenziato", "ml", 64, used: 40, 2),
        .init("Bagni e sanitari", nil, "Montaggio di sanitario sospeso con cassetta a incasso", "n°", 220, used: 0, 8),
        .init("Bagni e sanitari", nil, "Montaggio di piatto doccia e box in cristallo", "n°", 310, used: 0, 6),
        .init("Bagni e sanitari", nil, "Montaggio di vasca idromassaggio", "n°", 420, used: 351, 1, created: 600),
        .init("Impianto elettrico", nil, "Punto luce o presa, completo di placca", "n°", 85, used: 0, 11),
        .init("Impianto elettrico", nil, "Quadro elettrico di appartamento, fino a 24 moduli", "n°", 640, used: 14, 4),
        .init("Riscaldamento e climatizzazione", nil, "Caldaia a condensazione da 24 kW, fornitura e installazione", "n°", 2_450, used: 64, 2),
        .init("Riscaldamento e climatizzazione", nil, "Predisposizione per climatizzatore, con scarico condensa", "n°", 260, used: 40, 3),
        .init("Coperture e lattonerie", nil, "Gronda in rame con cicogne e giunzioni", "ml", 74, used: 75, 1),
        .init("Facciate ed esterni", nil, "Rifacimento di facciata con finitura ai silossani", "mq", 38, used: 9, 3),
        .init("Smaltimento e trasporti", nil, "Cassone da 7 mc per macerie, trasporto e conferimento", "vs.carico", 390, used: 3, 7),
        .init("Noli e attrezzature", nil, "Nolo di piattaforma aerea con operatore", "h", 72, used: 9, 2),
        .init("Opere varie", nil, "Operaio specializzato", "h", 38, used: 1, 9),
        .init("Opere varie", nil, "Manovale edile", "h", 29, used: 1, 8),
    ]
}

// MARK: - Ricerca IA

/// Una voce scritta in un preventivo passato (finta, come sul server `/api/ai/search`).
struct PastPrice: Identifiable, Hashable {
    let id: Int
    let quoteID, description, unit: String
    let price, quantity: Double
}

struct PriceSearch {
    let question: String
    let prices: [PriceItem]
    let past: [PastPrice]
    let summary: String

    private static let history: [PastPrice] = [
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
    ].enumerated().map { PastPrice(id: $0, quoteID: $1.0, description: $1.1, unit: $1.2, price: $1.3, quantity: $1.4) }

    /// La risposta del server. Le voci e i preventivi si riconoscono dal testo e dal codice.
    init(_ question: String, _ found: Assistant.Found, prices all: [PriceItem], quotes: [QuoteSummary]) {
        self.question = question
        summary = found.summary
        prices = found.listinoItems.compactMap { hit in all.first { $0.description == hit.description && $0.unit == (hit.unitOfMeasure ?? $0.unit) } }
        past = found.quoteItems.enumerated().compactMap { (index, item) -> PastPrice? in
            guard let quote = quotes.first(where: { $0.id == item.quoteId || $0.code == item.quoteCode }) else { return nil }
            return PastPrice(id: index, quoteID: quote.id, description: item.description, unit: item.unitOfMeasure ?? "",
                             price: item.unitPrice?.double ?? 0, quantity: item.quantity?.double ?? 0)
        }
    }

    init(_ question: String, prices all: [PriceItem], quoteDate: (String) -> Date?) {
        self.question = question
        // Basta che le parole comincino uguale: «piastrelle» trova «piastrellatura».
        let words = PriceText(question).words.map { String($0.prefix(7)) }
        func score(_ text: String) -> Int {
            let text = PriceText.plain(text).split { !$0.isLetter && !$0.isNumber }
            return words.count { word in text.contains { $0.hasPrefix(word) } }
        }
        func best<T>(_ items: [T], _ text: (T) -> String) -> [T] {
            let scored = items.map { ($0, score(text($0))) }
            guard let top = scored.map(\.1).max(), top > 0 else { return [] }
            return scored.filter { $0.1 == top }.map(\.0)
        }
        let asked = PriceText(question)
        prices = Array(best(all.filter(\.isActive)) { "\($0.description) \($0.category) \($0.subcategory ?? "")" }
            .map { ($0, PriceText($0.description).similarity(to: asked)) }
            .sorted { $0.1 > $1.1 }.map(\.0).prefix(6))
        past = best(Self.history.filter { quoteDate($0.quoteID) != nil }, \.description)
            .sorted { quoteDate($0.quoteID)! > quoteDate($1.quoteID)! }

        // Il riassunto parla di una sola unità di misura: la più frequente.
        let units = prices.map(\.unit) + past.map(\.unit)
        guard let unit = Dictionary(grouping: units, by: \.self).max(by: { ($0.value.count, $0.key) < ($1.value.count, $1.key) })?.key else {
            summary = ""
            return
        }
        func range(_ values: [Double]) -> String {
            let low = values.min()!, high = values.max()!
            return low == high ? "a \(Format.currency(low))" : "da \(Format.currency(low)) a \(Format.currency(high))"
        }
        let listed = prices.filter { $0.unit == unit }.map(\.price), used = past.filter { $0.unit == unit }.map(\.price)
        var text = listed.isEmpty ? "Nel listino non c'è una voce così." : "Nel listino sta \(range(listed)) / \(unit)."
        if !used.isEmpty {
            text += " Nei preventivi passati l'hai messa \(range(used)), in media \(Format.currency(used.reduce(0, +) / Double(used.count))) / \(unit)."
        }
        summary = text
    }
}
