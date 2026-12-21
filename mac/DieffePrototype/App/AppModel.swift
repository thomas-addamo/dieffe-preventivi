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

    var group: Group? {
        switch self {
        case .home, .preventivi, .extra, .clienti, .cantieri: .lavoro
        case .listino, .comunicazioni, .statistiche: .strumenti
        case .utenti, .sessioni, .audit, .notifica: .admin
        case .cestino: nil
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

    /// SF Symbols: nella barra laterale il sistema usa la versione piena quando la voce è selezionata.
    var symbol: String {
        switch self {
        case .home: "house"
        case .preventivi: "doc.text"
        case .extra: "doc.badge.plus"
        case .clienti: "person.2"
        case .cantieri: "hammer"
        case .listino: "list.bullet.rectangle.portrait"
        case .comunicazioni: "envelope"
        case .statistiche: "chart.bar.xaxis"
        case .utenti: "person.crop.circle.badge.checkmark"
        case .sessioni: "waveform.path.ecg"
        case .audit: "scroll"
        case .notifica: "bell.badge"
        case .cestino: "trash"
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
        default: nil
        }
    }
}

/// Stato dell'app prototipo.
@Observable
@MainActor
final class AppModel {
    var selection: AppSection? = .home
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
            selection = section
        }
    }

    var recentQuotes: [QuoteSummary] {
        SampleData.recentIDs.compactMap { id in quotes.first { $0.id == id } }
    }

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
        case .home: return Date.now.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(Locale(identifier: "it_IT"))).capitalized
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
