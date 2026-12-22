import SwiftUI

// Modelli dell'app: stessa forma di ios/Dieffe/Data/Models.swift. Li riempie il
// server (`Data/Server`) o, nella dimostrazione, i dati inventati.

enum QuoteStatus: String, Codable, CaseIterable, Identifiable, Hashable, Sendable {
    case draft, sent, accepted, rejected, archived

    var id: String { rawValue }

    var label: String {
        switch self {
        case .draft: "Bozza"
        case .sent: "Inviato"
        case .accepted: "Accettato"
        case .rejected: "Rifiutato"
        case .archived: "Archiviato"
        }
    }

    var pluralLabel: String {
        switch self {
        case .draft: "Bozze"
        case .sent: "Inviati"
        case .accepted: "Accettati"
        case .rejected: "Rifiutati"
        case .archived: "Archiviati"
        }
    }

    var color: Color {
        switch self {
        case .draft: .gray
        case .sent: .blue
        case .accepted: .green
        case .rejected: .red
        case .archived: .brown
        }
    }

    var symbol: String {
        switch self {
        case .draft: "pencil.circle"
        case .sent: "paperplane.circle"
        case .accepted: "checkmark.circle"
        case .rejected: "xmark.circle"
        case .archived: "archivebox.circle"
        }
    }
}

struct QuoteSummary: Identifiable, Hashable, Sendable {
    let id: String
    let code: String
    var title: String
    var status: QuoteStatus
    let createdAt: Date
    /// Ultima modifica: «accettato nel mese» usa questa data, come il sito.
    var updatedAt: Date
    var clientID: String?
    var clientName: String?
    let authorName: String
    var isExtra: Bool = false
    var parentID: String?
    /// Imponibile: al netto dello sconto, IVA esclusa.
    var total: Double
    var publicLinkActive: Bool = false
}

enum Format {
    /// Cifre all'italiana. Con «it_IT» il Mac scrive «9320,00 €» senza il punto
    /// sotto i diecimila, mentre l'app di oggi scrive «9.320,00 €»: il
    /// tedesco ha lo stesso identico formato, con il punto sempre.
    static let numbers = Locale(identifier: "de_DE")

    static func currency(_ value: Double) -> String {
        value.formatted(.currency(code: "EUR").locale(numbers))
    }

    /// Euro senza centesimi, per le cifre grandi: «49.610 €».
    static func currencyWhole(_ value: Double) -> String {
        value.formatted(.currency(code: "EUR").precision(.fractionLength(0)).locale(numbers))
    }

    /// Cifre brevi per le schede: «18,5 mila €», «1,2 mln €».
    static func compactCurrency(_ value: Double) -> String {
        let it = numbers
        if value >= 1_000_000 {
            return (value / 1_000_000).formatted(.number.precision(.fractionLength(0...1)).locale(it)) + " mln €"
        }
        if value >= 10_000 {
            return (value / 1_000).formatted(.number.precision(.fractionLength(0...1)).locale(it)) + " mila €"
        }
        return value.formatted(.number.precision(.fractionLength(0)).locale(it)) + " €"
    }

    static func count(_ n: Int, _ one: String, _ many: String) -> String {
        "\(n) \(n == 1 ? one : many)"
    }

    static func date(_ date: Date) -> String {
        date.formatted(.dateTime.day().month(.abbreviated).year().locale(Locale(identifier: "it_IT")))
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
