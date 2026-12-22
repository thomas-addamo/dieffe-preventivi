import Foundation

/// Un cliente: gli stessi campi del sito (`clients` in schema.ts).
struct ClientRecord: Identifiable, Hashable, Sendable {
    let id: String
    var name: String
    var email: String?
    var phone: String?
    var address: String?
    var vatNumber: String?
    var notes: String?
    let createdAt: Date

    /// Le prime lettere delle prime due parole, come sul sito.
    var initials: String {
        let letters = name.split(whereSeparator: \.isWhitespace).prefix(2).compactMap(\.first)
        return letters.isEmpty ? "?" : String(letters).uppercased()
    }

    var hasContacts: Bool { [email, phone, address, vatNumber].contains { $0 != nil } }
}

/// Un cliente con i suoi preventivi, dal più recente (cestino escluso).
struct ClientEntry: Identifiable, Hashable {
    let client: ClientRecord
    let quotes: [QuoteSummary]
    /// Solo i preventivi accettati: è il dato che conta davvero.
    let accepted: Double
    var id: String { client.id }

    init(_ client: ClientRecord, quotes: [QuoteSummary]) {
        self.client = client
        self.quotes = quotes
        accepted = quotes.filter { $0.status == .accepted }.reduce(0) { $0 + $1.total }
    }

    /// Nome, contatti, P.IVA e i preventivi collegati. Il telefono si trova
    /// anche scritto senza spazi.
    func matches(_ search: String) -> Bool {
        let needle = search.trimmingCharacters(in: .whitespaces)
        if needle.isEmpty { return true }
        let fields = [client.name, client.email, client.phone, client.vatNumber, client.address]
        if fields.contains(where: { $0?.localizedStandardContains(needle) ?? false }) { return true }
        let digits = needle.filter(\.isNumber)
        if digits.count >= 3, digits.count == needle.filter({ !$0.isWhitespace && $0 != "+" }).count,
           client.phone?.filter(\.isNumber).contains(digits) == true { return true }
        return quotes.contains { $0.code.localizedStandardContains(needle) || $0.title.localizedStandardContains(needle) }
    }
}

/// Gli stessi quattro ordinamenti del sito e dell'iPhone.
enum ClientSort: String, CaseIterable, Identifiable {
    case recent, name, quotes, value

    var id: String { rawValue }

    var label: String {
        switch self {
        case .recent: "Aggiunti di recente"
        case .name: "Nome (A→Z)"
        case .quotes: "Più preventivi"
        case .value: "Valore accettato"
        }
    }

    /// A parità vale il nome, così l'ordine non cambia da solo.
    func areInOrder(_ a: ClientEntry, _ b: ClientEntry) -> Bool {
        switch self {
        case .recent where a.client.createdAt != b.client.createdAt: a.client.createdAt > b.client.createdAt
        case .quotes where a.quotes.count != b.quotes.count: a.quotes.count > b.quotes.count
        case .value where a.accepted != b.accepted: a.accepted > b.accepted
        default: a.client.name.localizedStandardCompare(b.client.name) == .orderedAscending
        }
    }
}

/// Quello che si scrive nel foglio Nuovo / Modifica cliente.
struct ClientDraft: Equatable {
    var name = ""
    var email = ""
    var phone = ""
    var address = ""
    var vatNumber = ""
    var notes = ""

    init() {}

    init(_ client: ClientRecord) {
        name = client.name
        email = client.email ?? ""
        phone = client.phone ?? ""
        address = client.address ?? ""
        vatNumber = client.vatNumber ?? ""
        notes = client.notes ?? ""
    }

    static func clean(_ text: String) -> String? {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }

    var nameError: String? { Self.clean(name) == nil ? "Scrivi il nome del cliente" : nil }
    var emailError: String? {
        guard let email = Self.clean(email) else { return nil }
        return email.wholeMatch(of: /[^\s@]+@[^\s@]+\.[^\s@.]{2,}/) == nil ? "Questa email non sembra giusta" : nil
    }

    func apply(to client: inout ClientRecord) {
        client.name = Self.clean(name) ?? client.name
        client.email = Self.clean(email)
        client.phone = Self.clean(phone)
        client.address = Self.clean(address)
        client.vatNumber = Self.clean(vatNumber)
        client.notes = Self.clean(notes)
    }

    var json: JSON {
        ["name": Self.clean(name), "email": Self.clean(email), "phone": Self.clean(phone), "address": Self.clean(address),
         "vatNumber": Self.clean(vatNumber), "notes": Self.clean(notes)]
    }
}

// MARK: - Dati e azioni

extension DataStore {
    /// Ogni cliente con i suoi preventivi, in un solo passaggio.
    var clientEntries: [ClientEntry] {
        let byClient = Dictionary(grouping: quotes.filter { $0.clientID != nil }) { $0.clientID! }
        return clients.map { client in
            ClientEntry(client, quotes: (byClient[client.id] ?? []).sorted { $0.createdAt > $1.createdAt })
        }
    }

    func client(_ id: String?) -> ClientRecord? { id.flatMap { id in clients.first { $0.id == id } } }

    /// Torna l'id del nuovo cliente.
    func createClient(_ draft: ClientDraft) async throws -> String {
        guard allowsWriting() else { throw CancellationError() }
        var id = newID()
        if isLive { id = try await Server.shared.send("POST", "/api/clients", draft.json, as: Wire.ID.self).id }
        var client = ClientRecord(id: id, name: "", createdAt: .now)
        draft.apply(to: &client)
        clients.insert(client, at: 0)
        return id
    }

    func updateClient(_ id: String, with draft: ClientDraft) {
        guard allowsWriting(), let index = clients.firstIndex(where: { $0.id == id }) else { return }
        let old = clients[index]
        draft.apply(to: &clients[index])
        guard clients[index] != old else { return }
        if clients[index].name != old.name { showInQuotes(id, as: clients[index]) }
        send { try await Server.shared.send("PATCH", "/api/clients/\(id)", draft.json) }
    }

    /// Come sul server: il cliente sparisce subito, i suoi preventivi restano senza cliente.
    func deleteClient(_ id: String) {
        guard allowsWriting() else { return }
        clients.removeAll { $0.id == id }
        showInQuotes(id, as: nil)
        send { try await Server.shared.send("DELETE", "/api/clients/\(id)") }
    }

    /// Prima l'elenco e poi l'editor: così i preventivi non risultano «modificati ora».
    private func showInQuotes(_ id: String, as client: ClientRecord?) {
        for index in quotes.indices where quotes[index].clientID == id {
            quotes[index].clientID = client?.id
            quotes[index].clientName = client?.name
            openedEditor(for: quotes[index].id)?.clientChangedOutside(client)
        }
    }

    /// Il cliente scelto in una tendina; se è nuovo si crea.
    func ensureClient(_ pick: ClientPick, address: String = "") async throws -> String {
        if let id = pick.id { return id }
        var draft = ClientDraft()
        draft.name = pick.name
        draft.address = address
        return try await createClient(draft)
    }
}

/// Un cliente scelto in una tendina: uno che c'è già, o il nome di uno da creare.
struct ClientPick: Hashable {
    var id: String?
    var name: String
}

enum SampleClients {
    private static func day(_ ago: Int) -> Date { Calendar.current.date(byAdding: .day, value: -ago, to: .now)! }

    static let all: [ClientRecord] = [
        .init(id: "c1", name: "Famiglia Bianchi", email: "bianchi@posta.example", phone: "+39 333 555 0114",
              address: "Via Garibaldi 14, 10122 Torino (TO)", vatNumber: "BNCLRA80A41L219X",
              notes: "Preferiscono essere chiamati dopo le 18.\nChiavi in portineria.", createdAt: day(16)),
        .init(id: "c2", name: "Condominio Le Querce", email: "amministrazione@lequerce.example", phone: "+39 011 555 0127",
              address: "Via Roma 12, 10093 Collegno (TO)", vatNumber: "97500000019",
              notes: "Referente: l'amministratore. Le offerte passano in assemblea.", createdAt: day(31)),
        .init(id: "c3", name: "Marco Rossi", email: "marco.rossi@posta.example", phone: "+39 347 555 0162",
              address: "Corso Francia 88, 10098 Rivoli (TO)", createdAt: day(5)),
        .init(id: "c4", name: "Villa Ferri", email: "info@villaferri.example", phone: "+39 011 555 0183",
              address: "Strada della Collina 3, 10025 Pino Torinese (TO)", vatNumber: "IT01234500012", createdAt: day(71)),
        .init(id: "c5", name: "Giulia Conti", phone: "+39 320 555 0139", address: "Via Cibrario 40, 10143 Torino (TO)",
              createdAt: day(10)),
        .init(id: "c6", name: "Studio Marini", email: "segreteria@studiomarini.example", phone: "+39 011 555 0150",
              vatNumber: "IT01234500029", createdAt: day(152)),
        .init(id: "c7", name: "Anna Galli", email: "anna.galli@posta.example", createdAt: day(129)),
        .init(id: "c8", name: "Luca Moretti", email: "luca.moretti@posta.example", phone: "+39 338 555 0171",
              address: "Via Po 21, 10124 Torino (TO)", createdAt: day(41)),
        .init(id: "c9", name: "Agriturismo Il Poggio", email: "cantiere@ilpoggio.example", phone: "+39 0141 555 016",
              address: "Località Poggio 1, 14100 Asti (AT)", vatNumber: "IT01234500036", createdAt: day(98)),
        .init(id: "c10", name: "Logistica Est", email: "acquisti@logisticaest.example", vatNumber: "IT01234500043",
              createdAt: day(161)),
        .init(id: "c11", name: "Condominio Residenza dei Tigli, scala B", email: "amministrazione.residenzatigli@posta.example",
              phone: "+39 011 555 0198", address: "Viale dei Tigli 27, 10135 Torino (TO)", createdAt: day(3)),
        .init(id: "c12", name: "Elena Greco", address: "Via Nizza 102, 10126 Torino (TO)", createdAt: day(55)),
        .init(id: "c13", name: "Bar Centrale", createdAt: day(84)),
        .init(id: "c14", name: "Immobiliare Aurora", email: "tecnico@aurora.example", phone: "+39 011 555 0105",
              vatNumber: "IT01234500050", createdAt: day(120)),
    ]
}
