import SwiftUI

// Modelli del prototipo: stessa forma di ios/Dieffe/Data/Models.swift, ma con
// dati finti scritti nel codice (il prototipo non chiama il server).

enum QuoteStatus: String, CaseIterable, Identifiable, Hashable, Sendable {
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
    var clientName: String?
    let authorName: String
    var isExtra: Bool = false
    var parentID: String?
    /// Imponibile: al netto dello sconto, IVA esclusa.
    var total: Double
    var publicLinkActive: Bool = false
}

enum Format {
    static func currency(_ value: Double) -> String {
        value.formatted(.currency(code: "EUR").locale(Locale(identifier: "it_IT")))
    }

    static func date(_ date: Date) -> String {
        date.formatted(.dateTime.day().month(.abbreviated).year().locale(Locale(identifier: "it_IT")))
    }
}
