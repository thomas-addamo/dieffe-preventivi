import Foundation

/// Porta sul server le modifiche di un preventivo: confronta quello che si vede con
/// l'ultima versione salvata e manda solo le differenze. Così due persone sullo stesso
/// preventivo non si cancellano il lavoro, e se una richiesta non parte si riprende da lì.
@MainActor
final class QuoteSync {
    let id: String
    /// Quello che il server ha di sicuro.
    private(set) var saved: EditorQuote
    /// I posti di sezioni e voci sul server (possono avere dei buchi).
    private var places: [String: Int]

    private var path: String { "/api/quotes/\(id)" }

    init(_ detail: Wire.Detail) {
        id = detail.id
        saved = detail.quote
        places = detail.places
    }

    init(_ kept: Shelf.Kept) {
        id = kept.saved.id
        saved = kept.saved
        places = kept.places
    }

    /// Mette da parte su questo Mac il preventivo, con quello che non è ancora partito.
    func keepOnMac(_ quote: EditorQuote) {
        var draft = quote
        // Stato e blocco hanno le loro richieste: qui contano solo i contenuti.
        draft.status = saved.status
        draft.isLocked = saved.isLocked
        draft.lockOverride = saved.lockOverride
        Shelf.shared.keep(.init(saved: saved, places: places, draft: isSaved(quote) ? nil : draft))
    }

    func isSaved(_ quote: EditorQuote) -> Bool {
        header(quote, changedFrom: saved).isEmpty && quote.sections.map(Self.content) == saved.sections.map(Self.content)
    }

    /// Le foto hanno le loro richieste: qui non contano.
    private static func content(_ section: EditorSection) -> EditorSection {
        var section = section
        for index in section.items.indices { section.items[index].images = [] }
        return section
    }

    func save(_ quote: EditorQuote) async throws {
        let server = Server.shared
        let changes = header(quote, changedFrom: saved)
        if !changes.isEmpty {
            try await server.send("PATCH", path, changes)
            var new = quote
            new.sections = saved.sections
            saved = new
        }
        try await saveSections(quote)
        try await saveItems(quote)
        try await deleteMissing(quote)
        try await reorder(quote)
        saved = quote
    }

    private func header(_ new: EditorQuote, changedFrom old: EditorQuote) -> JSON {
        var json: JSON = [:]
        func put(_ key: String, _ value: Any?, if changed: Bool) { if changed { json.updateValue(value, forKey: key) } }
        put("title", new.title.trimmed ?? "Senza titolo", if: new.title != old.title)
        put("clientId", new.clientID, if: new.clientID != old.clientID)
        put("projectAddress", new.siteAddress.trimmed, if: new.siteAddress != old.siteAddress)
        put("vatRate", new.vatRate, if: new.vatRate != old.vatRate)
        let hasDiscount = new.discountType != nil
        put("discountType", new.discountType?.rawValue, if: new.discountType != old.discountType)
        put("discountValue", hasDiscount ? new.discountValue : nil, if: new.discountValue != old.discountValue || new.discountType != old.discountType)
        put("notes", new.notes.trimmed, if: new.notes != old.notes)
        put("paymentTerms", new.paymentTerms.trimmed, if: new.paymentTerms != old.paymentTerms)
        put("validUntil", new.validUntil.map { ServerDate.text(Day.of($0)) }, if: new.validUntil != old.validUntil)
        return json
    }

    private func saveSections(_ quote: EditorQuote) async throws {
        func bare(_ section: EditorSection) -> EditorSection {
            var section = section
            section.items = []
            return section
        }
        let known = Dictionary(uniqueKeysWithValues: saved.sections.map { ($0.id, bare($0)) })
        let changed = quote.sections.enumerated().filter { known[$1.id] != bare($1) }
        guard !changed.isEmpty else { return }
        try await upsert("sections", changed.map { $1.json(order: $0) })
        for (index, section) in changed {
            places[section.id] = index
            if let old = saved.sections.firstIndex(where: { $0.id == section.id }) {
                let items = saved.sections[old].items
                saved.sections[old] = section
                saved.sections[old].items = items
            } else {
                saved.sections.append(bare(section))
            }
        }
    }

    private func saveItems(_ quote: EditorQuote) async throws {
        func bare(_ item: EditorItem) -> EditorItem {
            var item = item
            item.images = []
            return item
        }
        var known: [String: (section: String, item: EditorItem)] = [:]
        for section in saved.sections { for item in section.items { known[item.id] = (section.id, bare(item)) } }
        var changed: [(section: String, place: Int, item: EditorItem)] = []
        for section in quote.sections {
            for (index, item) in section.items.enumerated() where known[item.id]?.section != section.id || known[item.id]?.item != bare(item) {
                changed.append((section.id, index, item))
            }
        }
        guard !changed.isEmpty else { return }
        try await upsert("items", changed.map { $0.item.json(section: $0.section, order: $0.place) })
        let moved = changed.filter { change in known[change.item.id].map { $0.section != change.section } ?? false }
        if !moved.isEmpty { try await checkSections(moved, in: quote) }
        let ids = Set(changed.map(\.item.id))
        for index in saved.sections.indices {
            saved.sections[index].items.removeAll { ids.contains($0.id) }
            saved.sections[index].items += changed.filter { $0.section == saved.sections[index].id }.map(\.item)
        }
        for change in changed { places[change.item.id] = change.place }
    }

    /// Il server ha spostato davvero le voci nella nuova sezione? Le versioni fino alla
    /// 4.16.1 le lasciano nella vecchia: lì si tolgono e si rimettono al posto giusto.
    private func checkSections(_ moved: [(section: String, place: Int, item: EditorItem)], in quote: EditorQuote) async throws {
        guard !Self.serverMovesItems else { return }
        let detail = try await Server.shared.get(path, as: Wire.Detail.self)
        let places = Dictionary(detail.sections.flatMap { section in section.items.map { ($0.id, section.id) } }, uniquingKeysWith: { a, _ in a })
        let stuck = moved.filter { places[$0.item.id] != $0.section }
        guard !stuck.isEmpty else { return Self.serverMovesItems = true }
        guard stuck.allSatisfy({ $0.item.images.isEmpty }) else {
            throw ServerError.message("Una voce con le foto non si può ancora spostare in un'altra sezione: rimettila dov'era.", status: 0)
        }
        // Se si interrompe a metà, qui c'è ancora tutto.
        keepOnMac(quote)
        for change in stuck {
            try await delete("items/\(change.item.id)")
            try await upsert("items", [change.item.json(section: change.section, order: change.place)])
        }
    }

    private static var serverMovesItems = false

    /// Uno solo con POST, tanti insieme con PUT (al massimo 200 alla volta).
    private func upsert(_ kind: String, _ list: [JSON]) async throws {
        if list.count == 1 { return _ = try await Server.shared.send("POST", "\(path)/\(kind)", list[0]) }
        for start in stride(from: 0, to: list.count, by: 200) {
            try await Server.shared.send("PUT", "\(path)/\(kind)", list: Array(list[start..<min(start + 200, list.count)]))
        }
    }

    private func deleteMissing(_ quote: EditorQuote) async throws {
        let sections = Set(quote.sections.map(\.id)), items = Set(quote.sections.flatMap(\.items).map(\.id))
        // Una sezione si porta via le sue voci: quelle spostate altrove sono già al loro posto.
        for section in saved.sections where !sections.contains(section.id) {
            try await delete("sections/\(section.id)")
            saved.sections.removeAll { $0.id == section.id }
        }
        for section in saved.sections {
            for item in section.items where !items.contains(item.id) {
                try await delete("items/\(item.id)")
                if let index = saved.sections.firstIndex(where: { $0.id == section.id }) { saved.sections[index].items.removeAll { $0.id == item.id } }
            }
        }
    }

    private func delete(_ what: String) async throws {
        do { try await Server.shared.send("DELETE", "\(path)/\(what)") } catch ServerError.message(_, status: 404) {}
    }

    private func reorder(_ quote: EditorQuote) async throws {
        func move(_ kind: String, _ ids: [String]) async throws {
            let moved = ids.enumerated().filter { places[$1] != $0 }
            guard !moved.isEmpty else { return }
            try await Server.shared.send("PATCH", "\(path)/\(kind)/reorder", list: moved.map { ["id": $1, "orderIndex": $0] })
            for (index, id) in moved { places[id] = index }
        }
        try await move("sections", quote.sections.map(\.id))
        for section in quote.sections { try await move("items", section.items.map(\.id)) }
    }

    /// Il cliente è stato rinominato o eliminato: sul server è già così.
    func clientChanged(_ client: ClientRecord?) {
        saved.clientID = client?.id
        saved.clientName = client?.name
    }

    /// Una versione nuova dal server.
    func replace(with detail: Wire.Detail) {
        saved = detail.quote
        places = detail.places
    }
}
