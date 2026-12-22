import Foundation

// Il listino come catalogo: categoria › sottocategoria › voce, nell'ordine di
// un computo metrico. Stesse regole di src/lib/price-list.

struct PriceItem: Identifiable, Hashable, Sendable {
    enum Source: String, Sendable { case manual, learned, imported }

    let id: String
    /// Lo assegna il catalogo: PAV.02.05 = categoria · sottocategoria · voce.
    var code = ""
    var description: String
    var unit: String
    var price: Double
    var category: String
    var subcategory: String?
    var notes: String?
    var isActive = true
    /// Il riordino automatico non la elimina e non la unisce ad altre.
    var isPinned = false
    var source = Source.manual
    var createdAt = Date.now
    var lastUsedAt: Date?
    var usageCount = 0

    var isUnused: Bool { lastUsedAt == nil }

    var json: JSON {
        ["description": description, "unitOfMeasure": unit, "unitPrice": price, "category": category, "subcategory": subcategory, "notes": notes,
         "pinned": isPinned, "isActive": isActive]
    }

    /// «12 preventivi · 3 giorni fa», «Mai usata».
    var usage: String {
        guard let lastUsedAt else { return "Mai usata" }
        let ago = Format.daysAgo(lastUsedAt)
        return usageCount > 0 ? "\(Format.count(usageCount, "preventivo", "preventivi")) · \(ago)" : "Usata \(ago)"
    }

    func matches(_ search: String) -> Bool {
        search.split(separator: " ").allSatisfy { word in
            description.localizedStandardContains(word) || code.localizedStandardContains(word)
                || category.localizedStandardContains(word) || (subcategory?.localizedStandardContains(word) ?? false)
        }
    }
}

extension Format {
    /// «oggi», «ieri», «3 settimane fa».
    static func daysAgo(_ date: Date) -> String {
        if Calendar.current.isDateInToday(date) { return "oggi" }
        if Calendar.current.isDateInYesterday(date) { return "ieri" }
        return ago(date)
    }

    static func ago(_ date: Date) -> String {
        // «22 secondi fa» cambierebbe a ogni sguardo.
        guard date < .now.addingTimeInterval(-60) else { return "adesso" }
        return date.formatted(.relative(presentation: .numeric, unitsStyle: .wide).locale(Locale(identifier: "it_IT")))
    }
}

// MARK: - Catalogo

/// Le 22 categorie fisse (src/lib/price-list/taxonomy.ts).
struct PriceCategory: Identifiable, Hashable, Sendable {
    let name: String
    let prefix: String
    /// Per riconoscere la categoria di una voce salvata o importata.
    let keywords: [String]
    var id: String { prefix }

    static let fallback = "Opere varie"

    static let all: [PriceCategory] = [
        .init(name: "Cantiere e sicurezza", prefix: "CAN", keywords: ["cantiere", "sicurezza", "ponteggi", "ponteggio", "recinzion", "allestimento", "pulizia"]),
        .init(name: "Demolizioni e rimozioni", prefix: "DEM", keywords: ["demoli", "rimozion", "smontaggio", "rimuov", "spicconatura", "scrostatura"]),
        .init(name: "Scavi e movimenti terra", prefix: "SCA", keywords: ["scavo", "scavi", "rinterro", "sbancamento"]),
        .init(name: "Strutture e murature", prefix: "MUR", keywords: ["muratur", "muro", "tramezz", "laterizi", "cemento armato", "pilastr", "solaio", "architrave", "fondazion", "calcestruzzo", "blocchi"]),
        .init(name: "Massetti e sottofondi", prefix: "MAS", keywords: ["massetto", "sottofondo", "autolivellante", "caldana"]),
        .init(name: "Intonaci e rasature", prefix: "INT", keywords: ["intonac", "rasatur", "rasante", "stucc"]),
        .init(name: "Cartongesso e controsoffitti", prefix: "CAR", keywords: ["cartongesso", "controsoffitt", "contropare", "lastre"]),
        .init(name: "Isolamenti e cappotto", prefix: "ISO", keywords: ["cappotto", "isolament", "isolante", "coibentazion", "termico", "eps", "lana di roccia"]),
        .init(name: "Impermeabilizzazioni", prefix: "IMP", keywords: ["impermeabil", "guaina", "membrana"]),
        .init(name: "Pavimenti", prefix: "PAV", keywords: ["pavimen", "parquet", "laminato", "gres", "battiscopa", "piastrell"]),
        .init(name: "Rivestimenti", prefix: "RIV", keywords: ["rivestiment", "mosaico", "listelli"]),
        .init(name: "Tinteggiature e decorazioni", prefix: "TIN", keywords: ["tinteggiatur", "pittura", "idropittura", "verniciatur", "smalto", "decoraz"]),
        .init(name: "Serramenti e infissi", prefix: "SER", keywords: ["serrament", "infiss", "finestr", "porta", "porte", "persian", "tapparell", "portoncino", "zanzarier"]),
        .init(name: "Impianto idraulico", prefix: "IDR", keywords: ["idraulic", "tubazion", "scarico", "scarichi", "adduzion", "acqua"]),
        .init(name: "Bagni e sanitari", prefix: "BAG", keywords: ["bagno", "sanitari", "wc", "lavabo", "bidet", "doccia", "vasca", "rubinett", "miscelator"]),
        .init(name: "Impianto elettrico", prefix: "ELE", keywords: ["elettric", "punto luce", "prese", "quadro", "interruttor", "cavi", "illuminazion"]),
        .init(name: "Riscaldamento e climatizzazione", prefix: "TER", keywords: ["caldaia", "termosifon", "radiator", "riscaldament", "climatizz", "condizionator", "pompa di calore", "radiante"]),
        .init(name: "Coperture e lattonerie", prefix: "COP", keywords: ["copertur", "tetto", "tegol", "coppi", "grondai", "lattoneri", "pluvial", "lucernari"]),
        .init(name: "Facciate ed esterni", prefix: "EST", keywords: ["facciat", "esterno", "esterni", "balcon", "terrazz", "giardin", "recinzion", "cortile"]),
        .init(name: "Smaltimento e trasporti", prefix: "SMA", keywords: ["smaltiment", "trasport", "discarica", "macerie", "conferimento", "cassone"]),
        .init(name: "Noli e attrezzature", prefix: "NOL", keywords: ["nolo", "noleggio", "piattaforma", "gru", "attrezzatur", "autocarro"]),
        .init(name: fallback, prefix: "VAR", keywords: []),
    ]

    private static let positions = Dictionary(uniqueKeysWithValues: all.enumerated().map { ($1.name, $0) })
    static func order(_ name: String) -> Int { positions[name] ?? all.count }
    static func prefix(_ name: String) -> String { positions[name].map { all[$0].prefix } ?? "VAR" }

    /// La categoria del catalogo più adatta, dal nome scritto e dalla descrizione.
    static func canonical(_ raw: String?, description: String = "") -> String {
        let name = PriceText.plain(raw ?? "")
        if let exact = all.first(where: { PriceText.plain($0.name) == name }) { return exact.name }
        let text = PriceText.plain(description)
        var best: (name: String, score: Int)?
        for category in all {
            let score = category.keywords.reduce(0) { $0 + (name.contains($1) ? 2 : 0) + (text.contains($1) ? 1 : 0) }
            if score > (best?.score ?? 0) { best = (category.name, score) }
        }
        return best?.name ?? fallback
    }
}

// MARK: - Somiglianza

/// La stessa lavorazione scritta in modi diversi (src/lib/price-list/similarity.ts).
struct PriceText: Sendable {
    /// Da qui in su due voci sono la stessa lavorazione.
    static let same = 0.82
    static let alike = 0.62

    private static let ignored: Set<String> = [
        "di", "del", "della", "dei", "degli", "delle", "da", "dal", "dalla", "in", "con", "per", "su", "sul", "sulla", "al",
        "alla", "ai", "ed", "il", "lo", "la", "gli", "le", "un", "uno", "una", "compreso", "compresa", "compresi", "incluso",
        "inclusa", "eseguito", "eseguita", "fornitura", "posa", "opera", "tipo", "come", "mediante", "ogni", "onere", "oneri",
        "regola", "arte", "materiale", "materiali", "relativo", "relativa",
    ]

    let words: Set<String>
    let measures: Set<String>
    let kind: String

    static func plain(_ text: String) -> String {
        text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "it_IT"))
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    init(_ text: String) {
        let text = Self.plain(text)
        let measure = /\d+(?:[.,]\d+)?\s*[x×]\s*\d+(?:[.,]\d+)?/
        measures = Set(text.matches(of: measure).map { String($0.output).replacing(" ", with: "").replacing(",", with: ".") })
        words = Set(text.replacing(measure, with: " ")
            .split { !$0.isLetter && !$0.isNumber }
            .filter { $0.count > 1 && !Self.ignored.contains(String($0)) && !$0.allSatisfy(\.isNumber) }
            .map { Self.stem(String($0)) })
        let lays = text.contains(/\bpos[ao]\b|\bposat/), supplies = text.contains(/\bfornitur/)
        kind = lays && supplies ? "fp" : lays ? "p" : supplies ? "f" : ""
    }

    private static func stem(_ word: String) -> String {
        word.count > 5 ? word.replacing(/(azione|azioni|amento|amenti|mente|ura|ure|i|e|o|a)$/, with: "") : word
    }

    func similarity(to other: PriceText) -> Double {
        guard !words.isEmpty, !other.words.isEmpty else { return 0 }
        let shared = Double(words.intersection(other.words).count)
        var score = 0.6 * (2 * shared / Double(words.count + other.words.count))
            + 0.4 * shared / Double(min(words.count, other.words.count))
        if !measures.isEmpty, !other.measures.isEmpty {
            if measures.isDisjoint(with: other.measures) { score *= 0.5 } else { score += 0.15 }
        }
        if !kind.isEmpty, !other.kind.isEmpty, kind != other.kind { score *= 0.6 }
        return min(1, score)
    }
}

// MARK: - Riordino

/// Cosa ha fatto l'ultimo riordino automatico.
struct TidyReport: Hashable, Sendable {
    struct Merge: Hashable, Sendable {
        let kept: String
        let removed: [String]
    }

    var date: Date
    var merged: [Merge] = []
    var deleted: [String] = []
    var categorized = 0
    var total = 0
    /// Il server manda solo qualche esempio: qui i conti veri.
    var deletedCount: Int?
    var mergedCount: Int?

    var summary: String {
        let count = mergedCount ?? merged.reduce(0) { $0 + $1.removed.count }
        let gone = deletedCount ?? deleted.count
        let parts = [
            gone == 0 ? nil : Format.count(gone, "eliminata", "eliminate"),
            count == 0 ? nil : Format.count(count, "unita", "unite"),
            categorized == 0 ? nil : Format.count(categorized, "catalogata", "catalogate"),
        ].compactMap(\.self)
        return parts.isEmpty ? "nessuna modifica necessaria" : parts.joined(separator: " · ")
    }

    var hasDetails: Bool { !merged.isEmpty || !deleted.isEmpty }
}

extension DataStore {
    static let retentionOptions = [6, 12, 18, 24, 36]

    /// Ordina il catalogo e rinumera i codici: va fatto dopo ogni cambio di posto.
    func setPrices(_ items: [PriceItem]) { prices = Self.catalogued(items) }

    nonisolated static func catalogued(_ items: [PriceItem]) -> [PriceItem] {
        // Le voci senza sottocategoria stanno in fondo alla categoria.
        var sorted = items.sorted { a, b in
            let first = PriceCategory.order(a.category), second = PriceCategory.order(b.category)
            if first != second { return first < second }
            if a.subcategory != b.subcategory {
                guard let left = a.subcategory else { return false }
                guard let right = b.subcategory else { return true }
                return left.localizedStandardCompare(right) == .orderedAscending
            }
            return a.description.localizedStandardCompare(b.description) == .orderedAscending
        }
        var subs: [String: [String: Int]] = [:], counters: [String: Int] = [:]
        for index in sorted.indices {
            let item = sorted[index]
            var sub = 0
            if let name = item.subcategory {
                sub = subs[item.category]?[name] ?? (subs[item.category]?.count ?? 0) + 1
                subs[item.category, default: [:]][name] = sub
            }
            let key = "\(item.category)|\(sub)"
            counters[key, default: 0] += 1
            sorted[index].code = String(format: "%@.%02d.%02d", PriceCategory.prefix(item.category), sub, counters[key]!)
        }
        return sorted
    }

    func price(_ id: String) -> PriceItem? { prices.first { $0.id == id } }
    var activePrices: [PriceItem] { prices.filter(\.isActive) }

    func updatePrice(_ id: String, _ change: (inout PriceItem) -> Void) {
        guard allowsWriting(), let index = prices.firstIndex(where: { $0.id == id }) else { return }
        let old = prices[index]
        change(&prices[index])
        let new = prices[index]
        guard new != old else { return }
        send { [self] in try await Server.shared.send("PUT", "/api/price-list/\(serverID(id))", new.json) }
    }

    /// Nuova o modificata: torna al suo posto nel catalogo, con il codice giusto.
    /// Torna `false` se non si può scrivere.
    @discardableResult
    func savePrice(_ item: PriceItem) -> Bool {
        guard allowsWriting() else { return false }
        let isNew = price(item.id) == nil
        setPrices(prices.filter { $0.id != item.id } + [item])
        send { [self] in
            if isNew {
                serverIDs[item.id] = try await Server.shared.send("POST", "/api/price-list", item.json, as: Wire.ID.self).id
            } else {
                try await Server.shared.send("PUT", "/api/price-list/\(serverID(item.id))", item.json)
            }
            pricesChanged()
        }
        return true
    }

    func deletePrices(_ ids: Set<String>) {
        guard allowsWriting() else { return }
        setPrices(prices.filter { !ids.contains($0.id) })
        savedPrices = savedPrices.filter { !ids.contains($0.value) }
        send { [self] in
            for id in ids { try await Server.shared.send("DELETE", "/api/price-list/\(serverID(id))") }
            pricesChanged()
        }
    }

    /// I codici li ridà il server: a cose fatte si rilegge il catalogo. Le voci appena
    /// create prendono il loro id vero, e i segnalibri le seguono.
    private func pricesChanged() {
        Task {
            guard pendingWrites == 0 else { return }
            savedPrices = savedPrices.mapValues(serverID)
            learnedPrices = Set(learnedPrices.map(serverID))
            try? await reloadPrices()
        }
    }

    func setPriceRetention(_ months: Int) {
        guard allowsWriting() else { return }
        priceRetention = months
        send { try await Server.shared.send("PATCH", "/api/price-list/maintenance", ["retentionMonths": months]) }
    }

    /// Un file Excel o CSV letto dal server. Con `confirms` le voci entrano nel listino.
    func importPrices(_ file: URL, confirms: Bool) async throws -> (items: [PriceItem], count: Int) {
        struct Reply: Decodable, Sendable {
            struct Row: Decodable, Sendable { let description: String, unitOfMeasure: String?, unitPrice: Wire.Value?, category: String? }
            let preview: [Row]?, count: Int?, imported: Int?
        }
        guard allowsWriting() else { throw CancellationError() }
        let access = file.startAccessingSecurityScopedResource()
        defer { if access { file.stopAccessingSecurityScopedResource() } }
        let data = try await Server.shared.upload("/api/price-list/import", Data(contentsOf: file), name: file.lastPathComponent,
                                                  type: "application/octet-stream", fields: confirms ? ["confirm": "true"] : [:])
        let reply = try JSONDecoder().decode(Reply.self, from: data)
        if confirms { try await reloadPrices() }
        let items = (reply.preview ?? []).map { row in
            PriceItem(id: newID(), description: row.description, unit: row.unitOfMeasure ?? "n°", price: row.unitPrice?.double ?? 0,
                             category: PriceCategory.canonical(row.category, description: row.description))
        }
        return (items, reply.imported ?? reply.count ?? items.count)
    }

    func subcategories(of category: String) -> [String] {
        Array(Set(prices.filter { $0.category == category }.compactMap(\.subcategory)))
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    /// La voce che dice già la stessa cosa, se c'è.
    func similarPrice(to description: String, unit: String, except id: String? = nil) -> PriceItem? {
        let text = PriceText(description)
        guard text.words.count > 1 else { return nil }
        return prices.filter { $0.id != id && $0.unit == unit }
            .map { ($0, PriceText($0.description).similarity(to: text)) }
            .filter { $0.1 >= PriceText.same }
            .max { $0.1 < $1.1 }?.0
    }

    // MARK: Riordino automatico

    private func limit(_ months: Int) -> Date {
        Calendar.current.date(byAdding: .month, value: -months, to: .now) ?? .distantPast
    }

    /// Le voci che il riordino eliminerà entro un mese, se non si usano.
    var pricesAtRisk: [PriceItem] {
        let soon = limit(priceRetention - 1)
        return prices.filter { !$0.isPinned && ($0.lastUsedAt ?? $0.createdAt) < soon }
    }

    /// Come di notte: elimina quelle ferme da troppo, unisce i doppioni. Le
    /// voci fissate non si toccano mai.
    func tidyPrices() async throws -> TidyReport {
        guard allowsWriting() else { throw CancellationError() }
        guard isLive else {
            // Il tempo che ci mette il server a rileggere il catalogo.
            try await Task.sleep(for: .seconds(1.6))
            return tidyHere()
        }
        await lastWrite?.value
        let reply = try await Server.shared.send("POST", "/api/price-list/maintenance", as: Wire.Tidying.Report.self)
        try await reloadPrices()
        priceReport = reply.report
        return reply.report
    }

    private func tidyHere() -> TidyReport {
        let old = limit(priceRetention)
        let expired = prices.filter { !$0.isPinned && ($0.lastUsedAt ?? $0.createdAt) < old }
        var report = TidyReport(date: .now, deleted: expired.map(\.description))
        let gone = Set(expired.map(\.id))
        var kept: [PriceItem] = []
        var merges: [String: [String]] = [:]
        // Prima le più usate: in un doppione resta quella.
        for item in prices.filter({ !gone.contains($0.id) }).sorted(by: { ($0.isPinned ? 1 : 0, $0.usageCount) > ($1.isPinned ? 1 : 0, $1.usageCount) }) {
            let text = PriceText(item.description)
            let twin = item.isPinned ? nil : kept.firstIndex {
                $0.unit == item.unit && $0.category == item.category && PriceText($0.description).similarity(to: text) >= PriceText.same
            }
            guard let twin else { kept.append(item); continue }
            merges[kept[twin].id, default: []].append(item.description)
            kept[twin].usageCount += item.usageCount
            kept[twin].lastUsedAt = [kept[twin].lastUsedAt, item.lastUsedAt].compactMap(\.self).max()
            for (key, value) in savedPrices where value == item.id { savedPrices[key] = kept[twin].id }
        }
        report.merged = kept.compactMap { item in merges[item.id].map { .init(kept: item.description, removed: $0) } }
        report.total = kept.count
        savedPrices = savedPrices.filter { !gone.contains($0.value) }
        setPrices(kept)
        priceReport = report
        return report
    }
}

// MARK: - Importa ed esporta

/// Il file da importare. Nella dimostrazione solo CSV: l'Excel lo legge il server,
/// come oggi (`/api/price-list/import`).
enum PriceFile {
    struct Failure: LocalizedError {
        let errorDescription: String?
        init(_ text: String) { errorDescription = text }
    }

    static func read(_ url: URL) throws -> [PriceItem] {
        guard url.pathExtension.lowercased() == "csv" else {
            throw Failure("Nella dimostrazione si può provare solo con un file CSV: l'Excel si legge con i tuoi dati.")
        }
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url),
              let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .windowsCP1252)
        else { throw Failure("Non riesco a leggere questo file.") }
        return try parse(text)
    }

    static func parse(_ text: String) throws -> [PriceItem] {
        let text = text.replacing("\u{FEFF}", with: "")
        // Excel in italiano separa con il punto e virgola.
        let first = text.prefix { !$0.isNewline }
        let separator: Character = first.contains(";") ? ";" : first.contains("\t") ? "\t" : ","
        var rows = records(text, separator)
        guard !rows.isEmpty else { throw Failure("Il file è vuoto.") }
        let header = rows.removeFirst().map(PriceText.plain)
        func column(_ names: String...) -> Int? { header.firstIndex { title in names.contains { title.contains($0) } } }
        guard let description = column("descriz"), let price = column("prezzo", "price") else {
            throw Failure("Mancano le colonne «descrizione» e «prezzo» nella prima riga del file.")
        }
        let unit = column("u.m", "unita", "misura"), category = header.firstIndex { $0.contains("categor") && !$0.contains("sotto") }
        let sub = column("sottocategor"), notes = column("note")

        let items = rows.compactMap { row -> PriceItem? in
            func value(_ index: Int?) -> String? {
                guard let index, row.indices.contains(index) else { return nil }
                // Un a capo dentro la casella di Excel diventa uno spazio.
                let text = row[index].split(whereSeparator: \.isNewline).joined(separator: " ").trimmingCharacters(in: .whitespaces)
                return text.isEmpty ? nil : text
            }
            guard let name = value(description),
                  let amount = value(price).flatMap({ SheetNumber.parse($0.replacing("€", with: "")) }), amount >= 0
            else { return nil }
            return PriceItem(id: UUID().uuidString, description: name, unit: value(unit) ?? "n°", price: amount,
                             category: PriceCategory.canonical(value(category), description: name),
                             subcategory: value(sub), notes: value(notes), source: .imported)
        }
        guard !items.isEmpty else { throw Failure("Nessuna voce trovata nel file.") }
        return items
    }

    /// Righe e colonne, con i campi tra virgolette (che possono contenere virgole e a capo).
    private static func records(_ text: String, _ separator: Character) -> [[String]] {
        var rows: [[String]] = [], row: [String] = [], field = "", quoted = false
        let characters = Array(text)
        var index = 0
        while index < characters.count {
            let character = characters[index]
            if quoted {
                if character == "\"", index + 1 < characters.count, characters[index + 1] == "\"" {
                    field.append("\"")
                    index += 1
                } else if character == "\"" { quoted = false } else { field.append(character) }
            } else if character == "\"" { quoted = true
            } else if character == separator { row.append(field); field = ""
            } else if character.isNewline { rows.append(row + [field]); row = []; field = ""
            } else { field.append(character) }
            index += 1
        }
        if !field.isEmpty || !row.isEmpty { rows.append(row + [field]) }
        return rows.filter { !$0.allSatisfy { $0.trimmingCharacters(in: .whitespaces).isEmpty } }
    }

    /// Le stesse colonne del file Excel di oggi.
    static func csv(_ items: [PriceItem]) -> String {
        func cell(_ text: String) -> String {
            text.contains { ";\"\n".contains($0) } ? "\"\(text.replacing("\"", with: "\"\""))\"" : text
        }
        let rows = items.map { item in
            [item.code, item.description, item.unit, SheetNumber.text(item.price), item.category,
             item.subcategory ?? "", item.notes ?? "", item.isActive ? "Sì" : "No"].map(cell).joined(separator: ";")
        }
        return "\u{FEFF}" + (["Codice;Descrizione;U.M.;Prezzo Unitario;Categoria;Sottocategoria;Note;Attiva"] + rows).joined(separator: "\r\n")
    }
}
