import SwiftUI

/// Le impostazioni dell'azienda (`company_settings`): le cambia solo l'amministratore.
struct CompanySettings: Equatable {
    enum Template: String, CaseIterable, Identifiable {
        case classic, modern, minimal
        var id: String { rawValue }
        var label: String {
            switch self {
            case .classic: "Classico"
            case .modern: "Moderno"
            case .minimal: "Minimale"
            }
        }
    }

    var name = SampleCompany.name
    var vatNumber = SampleCompany.vat
    var phone = SampleCompany.phone
    var email = SampleCompany.email
    var website = "esempio.it"
    var address = SampleCompany.address
    var logo: Data?

    var vatRate = 10.0
    var template = Template.classic
    var primaryColor = "#1E40AF"
    var accentColor = "#059669"
    var paymentTerms = QuoteOptions.paymentTerms[0]
    var notes = "Possibilità di portare in detrazione la spesa al 50% in 10 anni."

    var senderEmail = "preventivi@esempio.it"
    var prefix = "P"
    var notifiesOnAccept = true
    var notifiesOnReject = false
    var isAIEnabled = true

    private static func isEmail(_ text: String) -> Bool { text.wholeMatch(of: /[^\s@]+@[^\s@]+\.[^\s@.]{2,}/) != nil }

    var nameError: String? { name.trimmingCharacters(in: .whitespaces).isEmpty ? "Scrivi il nome dell'azienda" : nil }
    var emailError: String? { email.isEmpty || Self.isEmail(email) ? nil : "Questa email non sembra giusta" }
    var senderError: String? { senderEmail.isEmpty || Self.isEmail(senderEmail) ? nil : "Questa email non sembra giusta" }
    var isValid: Bool { nameError == nil && emailError == nil && senderError == nil }
}

/// Le preferenze di chi scrive, salvate su questo Mac (`editor-prefs.ts`).
@Observable
@MainActor
final class WritingPrefs {
    static let shared = WritingPrefs()
    static let delays = [1, 2, 3, 5, 10]

    /// La tendina «Dal listino» mentre si scrive una voce.
    var showsPriceMatches: Bool { didSet { save(showsPriceMatches, "writing.priceMatches") } }
    var suggestsPrices: Bool { didSet { save(suggestsPrices, "writing.priceSuggestions") } }
    var correctsTitle: Bool { didSet { save(correctsTitle, "writing.correctsTitle") } }
    var correctsDescriptions: Bool { didSet { save(correctsDescriptions, "writing.correctsDescriptions") } }
    var correctsNotes: Bool { didSet { save(correctsNotes, "writing.correctsNotes") } }
    var delay: Int { didSet { save(delay, "writing.delay") } }

    /// «Scrittura libera»: nessun suggerimento mentre si scrive.
    var isFree: Bool {
        get { !showsPriceMatches && !suggestsPrices }
        set { showsPriceMatches = !newValue; suggestsPrices = !newValue }
    }

    private init() {
        func on(_ key: String) -> Bool { UserDefaults.standard.object(forKey: key) as? Bool ?? true }
        showsPriceMatches = on("writing.priceMatches")
        suggestsPrices = on("writing.priceSuggestions")
        correctsTitle = on("writing.correctsTitle")
        correctsDescriptions = on("writing.correctsDescriptions")
        correctsNotes = on("writing.correctsNotes")
        delay = UserDefaults.standard.object(forKey: "writing.delay") as? Int ?? 3
    }

    private func save(_ value: Any, _ key: String) { UserDefaults.standard.set(value, forKey: key) }
}

// MARK: - Creare un preventivo

/// Il foglio aperto sopra la finestra: uno solo, così si passa dall'uno all'altro.
enum QuoteSheet: Identifiable, Hashable {
    case new(client: String? = nil)
    case importFile
    case duplicate(String)
    var id: Self { self }
}

/// Quello che serve per creare un preventivo; ciò che manca arriva dalle impostazioni.
struct NewQuote {
    var title: String
    var clientName: String?
    var address = ""
    var vatRate: Double?
    var notes: String?
    var paymentTerms: String?
    var sections: [EditorSection] = []
}

extension DataStore {
    private static var year: Int { Calendar.current.component(.year, from: .now) }

    func quoteCode(_ number: Int) -> String {
        "\(company.prefix.isEmpty ? "PREV" : company.prefix)-\(Self.year)-\(String(format: "%03d", number))"
    }

    /// Il numero del prossimo preventivo. Un codice già usato, anche nel cestino, si salta:
    /// dopo un azzeramento del contatore due preventivi avrebbero lo stesso.
    var nextQuoteNumber: Int {
        let used = Set(quotes.map(\.code) + trash.map(\.quote.code))
        var number = (counters[Self.year] ?? 0) + 1
        while used.contains(quoteCode(number)) { number += 1 }
        return number
    }

    func takeQuoteCode() -> String {
        let number = nextQuoteNumber
        counters[Self.year] = number
        return quoteCode(number)
    }

    func resetCounter() { counters[Self.year] = 0 }

    /// Il cliente con questo nome; se non c'è ancora si crea.
    func ensureClient(_ name: String, address: String = "") {
        guard !clients.contains(where: { $0.name == name }) else { return }
        var draft = ClientDraft()
        draft.name = name
        draft.address = address
        createClient(draft)
    }
}

extension AppModel {
    /// Come `createQuote` sul server: bozza con il codice successivo e i valori predefiniti dell'azienda.
    @discardableResult
    func createQuote(_ new: NewQuote) -> String {
        let company = store.company
        if let name = new.clientName { store.ensureClient(name) }
        let summary = QuoteSummary(id: "q\(UUID().uuidString.prefix(6))", code: store.takeQuoteCode(), title: new.title, status: .draft,
                                   createdAt: .now, updatedAt: .now, clientName: new.clientName, authorName: currentUser.firstName, total: 0)
        let quote = EditorQuote(id: summary.id, code: summary.code, title: summary.title, status: .draft, clientName: new.clientName,
                                siteAddress: new.address, validUntil: nil, vatRate: new.vatRate ?? company.vatRate, discountType: nil, discountValue: 0,
                                notes: new.notes ?? company.notes, paymentTerms: new.paymentTerms ?? company.paymentTerms,
                                isLocked: false, isExtra: false, parentID: nil, authorName: summary.authorName, createdAt: summary.createdAt,
                                publicLinkActive: false, sections: new.sections.isEmpty ? [.new(code: "A")] : new.sections, survey: [])
        store.adopt(quote)
        quotes.insert(summary, at: 0)
        store.updateSummary(from: quote)
        return summary.id
    }

    /// Chiude il foglio e apre l'editor sul preventivo appena creato.
    func openCreated(_ id: String, message: String, startsWriting: Bool = false) {
        quoteSheet = nil
        editorMessage = message
        startsWritingQuote = startsWriting ? id : nil
        openQuote(id)
    }
}
