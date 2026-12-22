import Foundation

/// Un preventivo nel cestino: dopo 30 giorni il server lo elimina da solo.
struct TrashedQuote: Identifiable, Hashable {
    static let lifetime = 30

    var quote: QuoteSummary
    let deletedAt: Date
    var id: String { quote.id }

    /// Come sul sito: 30 meno i giorni interi passati.
    var daysLeft: Int { max(0, Self.lifetime - Int(Date.now.timeIntervalSince(deletedAt) / 86_400)) }
    var isUrgent: Bool { daysLeft <= 7 }

    func matches(_ search: String) -> Bool {
        search.isEmpty || quote.title.localizedStandardContains(search) || quote.code.localizedStandardContains(search)
            || (quote.clientName?.localizedStandardContains(search) ?? false)
    }

    /// Ultimi eliminati in cima; un preventivo sta sopra i suoi lavori extra.
    static func areInOrder(_ a: TrashedQuote, _ b: TrashedQuote) -> Bool {
        a.deletedAt != b.deletedAt ? a.deletedAt > b.deletedAt : a.quote.code.localizedStandardCompare(b.quote.code) == .orderedAscending
    }
}

extension AppModel {
    /// Nel cestino vanno anche i lavori extra del preventivo, come sul sito.
    func moveToTrash(_ ids: Set<String>) {
        let all = ids.union(quotes.filter { $0.parentID.map(ids.contains) == true }.map(\.id))
        let now = Date.now
        store.trash += quotes.filter { all.contains($0.id) }.map { TrashedQuote(quote: $0, deletedAt: now) }
        store.trash.sort(by: TrashedQuote.areInOrder)
        store.keepContents(all)
        quotes.removeAll { all.contains($0.id) }
        recentIDs.removeAll { all.contains($0) }
        if case .quote(let id) = selection, all.contains(id) { select(.preventivi) }
    }

    /// Un preventivo e i suoi extra tornano insieme, come insieme erano stati
    /// eliminati; un extra da solo riporta il suo preventivo, se è qui anche lui.
    func restoredFamily(_ ids: Set<String>) -> Set<String> {
        let trash = store.trash
        let parents = Set(trash.filter { ids.contains($0.id) }.compactMap(\.quote.parentID)).intersection(trash.map(\.id))
        let mains = ids.union(parents)
        return mains.union(trash.filter { $0.quote.parentID.map(ids.contains) == true }.map(\.id))
    }

    /// Tornano in Preventivi come bozza, come sul sito.
    func restoreFromTrash(_ ids: Set<String>) {
        let all = restoredFamily(ids)
        let back = store.trash.filter { all.contains($0.id) }.map { item in
            var quote = item.quote
            quote.status = .draft
            quote.updatedAt = .now
            return quote
        }
        guard !back.isEmpty else { return }
        store.trash.removeAll { all.contains($0.id) }
        quotes = (quotes + back).sorted { $0.createdAt > $1.createdAt }
        store.restoreContents(all)
    }

    /// Con un preventivo se ne vanno anche i suoi extra che sono nel cestino.
    func doomedFamily(_ ids: Set<String>) -> Set<String> {
        ids.union(store.trash.filter { $0.quote.parentID.map(ids.contains) == true }.map(\.id))
    }

    func deleteForever(_ ids: Set<String>) {
        let all = doomedFamily(ids)
        store.trash.removeAll { all.contains($0.id) }
        store.dropContents(all)
    }
}
