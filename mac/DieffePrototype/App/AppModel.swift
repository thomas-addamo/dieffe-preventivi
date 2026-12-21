import SwiftUI

/// Le sezioni della barra laterale (PROGETTO.md §3.1), nell'ordine in cui compaiono.
enum AppSection: String, CaseIterable, Identifiable, Hashable {
    case home, preventivi, extra, clienti, cantieri
    case listino, comunicazioni, statistiche
    case utenti, sessioni, audit, notifica
    case cestino

    var id: String { rawValue }

    enum Group: String, CaseIterable {
        case lavoro = "Lavoro"
        case strumenti = "Strumenti"
        case admin = "Amministrazione"
    }

    var group: Group {
        switch self {
        case .home, .preventivi, .extra, .clienti, .cantieri: .lavoro
        case .listino, .comunicazioni, .statistiche, .cestino: .strumenti
        case .utenti, .sessioni, .audit, .notifica: .admin
        }
    }

    var title: String {
        switch self {
        case .home: "Home"
        case .preventivi: "Preventivi"
        case .extra: "Lavori extra"
        case .clienti: "Clienti"
        case .cantieri: "Cantieri"
        case .listino: "Listino"
        case .comunicazioni: "Comunicazioni"
        case .statistiche: "Statistiche"
        case .utenti: "Utenti"
        case .sessioni: "Sessioni attive"
        case .audit: "Audit log"
        case .notifica: "Invia notifica"
        case .cestino: "Cestino"
        }
    }

    /// SF Symbols scelti per avere lo stesso peso visivo (niente simboli con
    /// assi, badge o dettagli fitti). La barra laterale usa la versione piena
    /// (`.fill`) solo sulla voce selezionata.
    var symbol: String {
        switch self {
        case .home: "house"
        case .preventivi: "doc.text"
        case .extra: "doc.badge.plus"
        case .clienti: "person.2"
        case .cantieri: "hammer"
        case .listino: "list.bullet.rectangle"
        case .comunicazioni: "envelope"
        case .statistiche: "chart.bar"
        case .cestino: "trash"
        case .utenti: "person.crop.circle"
        case .sessioni: "laptopcomputer.and.iphone"
        case .audit: "list.bullet.clipboard"
        case .notifica: "bell"
        }
    }

    /// ⌘1…⌘8, come nel menu dell'app Electron di oggi.
    var shortcut: KeyEquivalent? {
        switch self {
        case .home: "1"
        case .preventivi: "2"
        case .extra: "3"
        case .clienti: "4"
        case .cantieri: "5"
        case .listino: "6"
        case .comunicazioni: "7"
        case .statistiche: "8"
        case .cestino: nil
        default: nil
        }
    }
}

/// Una voce selezionabile della barra laterale: una sezione o un preventivo
/// aperto di recente. Un solo tipo di selezione = frecce della tastiera,
/// evidenziazione e VoiceOver uguali per tutte le righe.
enum SidebarItem: Hashable {
    case section(AppSection)
    case quote(String)

    var section: AppSection {
        switch self {
        case .section(let section): section
        case .quote: .preventivi
        }
    }
}

/// Stato dell'app prototipo.
@Observable
@MainActor
final class AppModel {
    var selection: SidebarItem? = .section(.home)
    var quotes: [QuoteSummary] = SampleData.quotes
    var searchText = ""
    var showNewQuote = false
    var showNotifications = false
    var isAdmin = true
    var userName = "Thomas Addamo"
    var userRole = "Amministratore"

    init() {
        // Per gli screenshot: -DieffeSection preventivi
        if let raw = UserDefaults.standard.string(forKey: "DieffeSection"), let section = AppSection(rawValue: raw) {
            selection = .section(section)
        }
    }

    var recentIDs: [String] = SampleData.recentIDs

    var recentQuotes: [QuoteSummary] {
        recentIDs.compactMap { id in quotes.first { $0.id == id } }
    }

    var currentSection: AppSection { selection?.section ?? .home }

    func select(_ section: AppSection) { selection = .section(section) }

    /// Apre un preventivo: va in cima ai recenti (massimo 5), come sull'iPhone.
    func openQuote(_ id: String) {
        recentIDs.removeAll { $0 == id }
        recentIDs.insert(id, at: 0)
        if recentIDs.count > 5 { recentIDs.removeLast(recentIDs.count - 5) }
        selection = .quote(id)
    }

    func removeFromRecents(_ id: String) {
        recentIDs.removeAll { $0 == id }
        if selection == .quote(id) { select(.preventivi) }
    }

    func quote(_ id: String) -> QuoteSummary? { quotes.first { $0.id == id } }

    /// Contatore accanto alla voce della barra laterale (0 = nessun contatore).
    func badge(for section: AppSection) -> Int {
        switch section {
        case .preventivi: quotes.filter { !$0.isExtra && $0.status == .draft }.count
        case .extra: quotes.filter { $0.isExtra && $0.status == .draft }.count
        case .cestino: SampleData.trashCount
        default: 0
        }
    }

    func subtitle(for section: AppSection) -> String {
        switch section {
        case .home:
            // «Lunedì 21 dicembre»: in italiano maiuscola solo la prima lettera.
            let text = Date.now.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(Locale(identifier: "it_IT")))
            return text.prefix(1).uppercased() + text.dropFirst()
        case .preventivi:
            let all = quotes.filter { !$0.isExtra }
            let toSend = all.filter { $0.status == .draft }.count
            return "\(all.count) preventivi · \(toSend) da inviare"
        case .extra: return "\(quotes.filter(\.isExtra).count) lavori extra"
        case .cestino: return "\(SampleData.trashCount) elementi · si svuota dopo 30 giorni"
        default: return ""
        }
    }
}
