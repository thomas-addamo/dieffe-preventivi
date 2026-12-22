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

    var name = ""
    var vatNumber = ""
    var phone = ""
    var email = ""
    var website = ""
    var address = ""
    var logo: Data?
    var logoURL: URL?

    var vatRate = 10.0
    var template = Template.classic
    var primaryColor = "#1E40AF"
    var accentColor = "#059669"
    var paymentTerms = ""
    var notes = ""

    var senderEmail = ""
    var prefix = "P"
    var notifiesOnAccept = true
    var notifiesOnReject = false
    var isAIEnabled = true

    /// L'azienda della dimostrazione.
    static let sample = CompanySettings(name: SampleCompany.name, vatNumber: SampleCompany.vat, phone: SampleCompany.phone, email: SampleCompany.email,
                                        website: "esempio.it", address: SampleCompany.address, paymentTerms: QuoteOptions.paymentTerms[0],
                                        notes: "Possibilità di portare in detrazione la spesa al 50% in 10 anni.", senderEmail: "preventivi@esempio.it")

    var json: JSON {
        ["companyName": name.trimmed ?? name, "address": address.trimmed, "vatNumber": vatNumber.trimmed, "email": email.trimmed, "phone": phone.trimmed,
         "website": website.trimmed, "defaultVatRate": vatRate, "pdfTemplate": template.rawValue, "primaryColor": primaryColor, "accentColor": accentColor,
         "emailFromAddress": senderEmail.trimmed, "quotePrefix": prefix, "notifyTeamOnAccept": notifiesOnAccept, "notifyTeamOnReject": notifiesOnReject,
         "defaultPaymentTerms": paymentTerms.trimmed, "defaultQuoteNotes": notes.trimmed, "aiEnabled": isAIEnabled]
    }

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

    /// La tendina «Dai preventivi passati» mentre si scrive una voce.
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
    /// Con l'id del cliente, se si parte dalla sua scheda.
    case new(client: String? = nil)
    case importFile
    case duplicate(String)
    var id: Self { self }
}

/// Quello che serve per creare un preventivo; ciò che manca arriva dalle impostazioni.
struct NewQuote {
    var title: String
    var client: ClientPick?
    var address = ""
    var vatRate: Double?
    var notes: String?
    var paymentTerms: String?
    var validUntil: String?
    /// Dati del cliente letti da un documento.
    var clientDetails = ClientDraft()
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

    func resetCounter() {
        guard allowsWriting() else { return }
        counters[Self.year] = 0
        send { try await Server.shared.send("POST", "/api/settings/reset-counter") }
    }

    func saveCompany(_ new: CompanySettings) {
        guard allowsWriting() else { return }
        let old = company
        company = new
        guard new != old else { return }
        send { [self] in
            let server = Server.shared
            try await server.send("PUT", "/api/settings", new.json)
            guard new.logo != old.logo else { return }
            if let logo = new.logo {
                guard let type = LogoType(logo) else { throw ServerError.message("Il logo deve essere PNG, JPG, WEBP o SVG.", status: 0) }
                _ = try await server.upload("/api/settings/logo", logo, name: "logo.\(type.rawValue)", type: type.mime)
            } else {
                try await server.send("DELETE", "/api/settings/logo")
            }
            if let settings = try await server.get("/api/settings", as: Wire.Settings?.self) { company.logoURL = settings.company.logoURL }
        }
    }
}

/// Il formato di un'immagine, dai suoi primi byte.
private enum LogoType: String {
    case png, jpg, webp, svg

    init?(_ data: Data) {
        let head = [UInt8](data.prefix(12))
        if head.starts(with: [0x89, 0x50, 0x4E, 0x47]) { self = .png
        } else if head.starts(with: [0xFF, 0xD8]) { self = .jpg
        } else if head.starts(with: Array("RIFF".utf8)), head.suffix(4) == Array("WEBP".utf8)[...] { self = .webp
        } else if String(data: data.prefix(512), encoding: .utf8)?.contains("<svg") == true || data.prefix(5) == Data("<?xml".utf8) { self = .svg
        } else { return nil }
    }

    var mime: String {
        switch self {
        case .png: "image/png"
        case .jpg: "image/jpeg"
        case .webp: "image/webp"
        case .svg: "image/svg+xml"
        }
    }
}

extension AppModel {
    /// Come `createQuote` sul server: bozza con il codice successivo e i valori predefiniti
    /// dell'azienda. Torna l'id del preventivo nuovo.
    func createQuote(_ new: NewQuote) async throws -> String {
        guard store.allowsWriting() else { throw CancellationError() }
        if store.isLive { return try await createOnServer(new) }
        let company = store.company
        var clientID: String?
        if let client = new.client { clientID = try await store.ensureClient(client, address: new.clientDetails.address) }
        let clientName = store.client(clientID)?.name
        let summary = QuoteSummary(id: newID(), code: store.takeQuoteCode(), title: new.title, status: .draft, createdAt: .now, updatedAt: .now,
                                   clientID: clientID, clientName: clientName, authorName: currentUser.firstName, total: 0)
        let quote = EditorQuote(id: summary.id, code: summary.code, title: summary.title, status: .draft, clientID: clientID, clientName: clientName,
                                siteAddress: new.address, validUntil: nil, vatRate: new.vatRate ?? company.vatRate, discountType: nil, discountValue: 0,
                                notes: new.notes ?? company.notes, paymentTerms: new.paymentTerms ?? company.paymentTerms,
                                isLocked: false, isExtra: false, parentID: nil, authorName: summary.authorName, createdAt: summary.createdAt,
                                publicLinkActive: false, sections: new.sections.isEmpty ? [.new(code: "A")] : new.sections, survey: [])
        store.adopt(quote)
        quotes.insert(summary, at: 0)
        store.updateSummary(from: quote)
        return summary.id
    }

    private func createOnServer(_ new: NewQuote) async throws -> String {
        let server = Server.shared
        var json: JSON = ["title": new.title, "projectAddress": new.address.trimmed]
        if let vat = new.vatRate { json["vatRate"] = vat }
        if let notes = new.notes { json["notes"] = notes }
        if let terms = new.paymentTerms { json["paymentTerms"] = terms }
        if let day = new.validUntil { json["validUntil"] = day }
        let id: String
        if new.sections.isEmpty {
            if let client = new.client { json["clientId"] = try await store.ensureClient(client, address: new.clientDetails.address) }
            id = try await server.send("POST", "/api/quotes", json, as: Wire.ID.self).id
        } else {
            // Da un documento: il server crea insieme preventivo, sezioni, voci e cliente.
            json["clientMode"] = new.client == nil ? "none" : new.client?.id == nil ? "new" : "existing"
            if let client = new.client {
                if let id = client.id { json["clientId"] = id } else {
                    var details = new.clientDetails
                    details.name = client.name
                    var fields = details.json
                    fields["notes"] = nil
                    json["client"] = fields.mapValues { $0 ?? NSNull() } as [String: Any]
                }
            }
            json["sections"] = new.sections.map { section in
                ["title": section.title, "description": section.detail ?? NSNull(), "lumpSumPrice": section.lumpSum ? section.lumpSumPrice : NSNull(),
                 "items": section.items.map { ["description": $0.description, "unitOfMeasure": $0.unit, "quantity": $0.quantity, "unitPrice": $0.unitPrice,
                                               "discount": $0.discount] as [String: Any] }] as [String: Any]
            }
            id = try await server.send("POST", "/api/quotes/import", json, as: Wire.ID.self).id
        }
        try await store.reloadQuotes()
        if new.client != nil, new.client?.id == nil { Task { await store.refresh(force: true) } }
        return id
    }

    /// Chiude il foglio e apre l'editor sul preventivo appena creato.
    func openCreated(_ id: String, message: String, startsWriting: Bool = false) {
        quoteSheet = nil
        editorMessage = message
        startsWritingQuote = startsWriting ? id : nil
        openQuote(id)
    }
}
