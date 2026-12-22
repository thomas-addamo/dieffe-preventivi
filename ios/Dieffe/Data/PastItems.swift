import Foundation
import Observation

/// Una voce già scritta in un preventivo (GET /api/quotes/past-items): ha preso
/// il posto del listino (I-004), non c'è niente da tenere in ordine.
struct PastItem: Decodable, Identifiable, Hashable {
    let id: String
    /// Con i formati, com'era scritta.
    let description: String
    /// Senza formati, su una riga.
    let text: String
    let unitOfMeasure: String
    let unitPrice: Double
    let quoteId: String
    let quoteCode: String
    let clientName: String?
    let quoteDate: String
    /// In quanti preventivi c'è, uguale e allo stesso prezzo.
    let count: Int

    /// «Rossi · PRV-2026-014 · 12/03/2026»
    var origin: String {
        ([clientName, quoteCode, Format.date(quoteDate)].compactMap(\.self)
            + (count > 1 ? ["in \(count) preventivi"] : [])).joined(separator: " · ")
    }

    /// La voce come riga di preventivo.
    var asQuoteItem: QuoteItem {
        QuoteItem(id: newID(), description: description, unitOfMeasure: unitOfMeasure, quantity: 1,
                  unitPrice: unitPrice, discount: 0, notes: nil, orderIndex: 0, images: [])
    }

    /// Tutte le parole cercate, nella voce, nel cliente o nel codice.
    func matches(_ words: [String]) -> Bool {
        let place = Self.fold("\(text) \(clientName ?? "") \(quoteCode)")
        return words.allSatisfy(place.contains)
    }

    static func words(_ search: String) -> [String] {
        fold(search).split { !$0.isLetter && !$0.isNumber }.map(String.init)
    }

    private static func fold(_ text: String) -> String {
        text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "it_IT"))
    }
}

/// Le voci dei preventivi passati, dalle più recenti.
@MainActor
@Observable
final class PastItemsStore {
    private(set) var items: [PastItem]?
    private(set) var error: String?

    func load() async {
        do {
            items = try await APIClient.shared.get("/api/quotes/past-items")
            error = nil
        } catch is CancellationError {
        } catch APIError.unauthorized {
        } catch {
            if (error as? URLError)?.code == .cancelled { return }
            self.error = error.localizedDescription
        }
    }
}
