import SwiftUI

// Le comunicazioni su carta intestata (src/lib/communications.ts).

enum RecipientKind: String, CaseIterable, Identifiable {
    case cliente, condomini, amministratore, architetto, altro
    var id: String { rawValue }

    var label: String {
        switch self {
        case .cliente: "Cliente"
        case .condomini: "Condòmini"
        case .amministratore: "Amministratore"
        case .architetto: "Architetto / D.L."
        case .altro: "Altro"
        }
    }

    /// La formula di apertura proposta.
    var salutation: String {
        switch self {
        case .cliente: "Spett.le"
        case .condomini: "Gent.mi Condòmini"
        case .amministratore: "Spett.le Amministrazione"
        case .architetto: "Egr. Arch."
        case .altro: "Alla c.a."
        }
    }

    var namePrompt: String {
        switch self {
        case .condomini: "Condominio Via Roma 12"
        case .architetto: "Mario Bianchi"
        default: "Nome \(label.lowercased())"
        }
    }
}

struct LetterRecipient: Identifiable, Hashable {
    var id = UUID()
    var kind: RecipientKind
    var salutation: String
    var name = ""
    var address = ""
    var email = ""
    var clientID: String?

    init(_ kind: RecipientKind, name: String = "", address: String = "", email: String = "") {
        self.kind = kind
        salutation = kind.salutation
        self.name = name
        self.address = address
        self.email = email
    }

    /// La formula segue il tipo solo se non è stata riscritta a mano.
    mutating func change(to kind: RecipientKind) {
        if RecipientKind.allCases.contains(where: { $0.salutation == salutation }) { salutation = kind.salutation }
        self.kind = kind
    }
}

// MARK: - Testo

/// Il testo di una lettera: paragrafi con la loro formattazione. Le misure sono in
/// punti tipografici, le stesse del PDF.
struct LetterDoc: Codable, Hashable {
    enum Family: String, Codable, CaseIterable {
        case sans, serif, mono

        var label: String {
            switch self {
            case .sans: "Helvetica"
            case .serif: "Times"
            case .mono: "Courier"
            }
        }
    }

    struct Style: Codable, Hashable {
        var bold = false
        var italic = false
        var underline = false
        var strike = false
        /// nil = la misura del paragrafo (11, o quella del titolo).
        var size: Double?
        var family = Family.sans
        var color: UInt32?
        var highlight: UInt32?
    }

    enum Kind: String, Codable, CaseIterable {
        case text, title, subtitle, heading, bullet, ordered, quote, divider

        var label: String {
            switch self {
            case .title: "Titolo"
            case .subtitle: "Sottotitolo"
            case .heading: "Intestazione"
            default: "Testo"
            }
        }

        var size: Double {
            switch self {
            case .title: 18
            case .subtitle: 15
            case .heading: 13
            default: 11
            }
        }

        var isHeading: Bool { self == .title || self == .subtitle || self == .heading }
        var isList: Bool { self == .bullet || self == .ordered }
    }

    enum Align: String, Codable, CaseIterable {
        case left, center, right, justify

        var label: String {
            switch self {
            case .left: "A sinistra"
            case .center: "Al centro"
            case .right: "A destra"
            case .justify: "Giustificato"
            }
        }

        var symbol: String { self == .justify ? "text.justify" : "text.align\(self == .left ? "left" : self == .center ? "center" : "right")" }
    }

    struct Paragraph: Codable, Hashable {
        var kind = Kind.text
        var align = Align.left
        /// Rientro degli elenchi, da 0.
        var level = 0
    }

    struct Span: Codable, Hashable {
        var text: String
        var style = Style()
    }

    struct Block: Codable, Hashable {
        var paragraph = Paragraph()
        var spans: [Span] = []
    }

    var blocks: [Block] = [Block()]

    static let sizes: [Double] = [8, 9, 10, 11, 12, 14, 16, 18, 20, 24, 28, 32]
    static let colors: [UInt32] = [0x16181D, 0x4B5563, 0x1E40AF, 0x2563EB, 0x059669, 0xB45309, 0xDC2626, 0x7C3AED, 0xDB2777]
    static let highlights: [UInt32] = [0xFEF08A, 0xBBF7D0, 0xBFDBFE, 0xFBCFE8, 0xFED7AA]

    var plain: String {
        blocks.map { $0.spans.map(\.text).joined() }.joined(separator: " ").split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    var isEmpty: Bool { plain.isEmpty }
}

// MARK: - Lettera

struct LetterDraft: Hashable {
    var subject = ""
    var recipients: [LetterRecipient] = []
    var body = LetterDoc()
    var place = "Torino"
    var day: Int? = Day.today
    var signatory = ""
    var hasStamp = true

    /// Come oggi: per salvare basta l'oggetto o il testo.
    var canSave: Bool { !subject.trimmingCharacters(in: .whitespaces).isEmpty || !body.isEmpty }
}

struct LetterRecord: Identifiable, Hashable {
    let id: String
    let code: String
    let createdAt: Date
    var draft: LetterDraft

    var title: String { draft.subject.isEmpty ? "Senza oggetto" : draft.subject }

    var detail: String {
        let names = draft.recipients.map(\.name).filter { !$0.isEmpty }.joined(separator: ", ")
        return names.isEmpty ? String(draft.body.plain.prefix(120)) : names
    }
}

/// La lettera sul tavolo. Resta qui anche se si va in un'altra pagina: niente si perde.
@Observable
@MainActor
final class LetterDesk {
    private let store: DataStore
    var draft = LetterDraft()
    private(set) var current: LetterRecord?
    /// Cambia a ogni lettera nuova, aperta o duplicata: la pagina torna in cima.
    private(set) var opened = 0
    /// L'ultima versione salvata o di partenza; nil = una copia da salvare.
    private var saved: LetterDraft?
    var showArchive = false
    var message: String?
    /// Quello che si stava per fare con modifiche non salvate.
    var pending: ((LetterDesk) -> Void)?

    init(store: DataStore) {
        self.store = store
        saved = draft
        // Per gli screenshot: -DieffeLetter COM-2026-003
        if let code = UserDefaults.standard.string(forKey: "DieffeLetter"), let record = store.letters.first(where: { $0.code == code }) { open(record) }
    }

    var isDirty: Bool { draft != saved }

    /// Prima di cambiare lettera si chiede, se c'è qualcosa di non salvato.
    func start(_ action: @escaping (LetterDesk) -> Void) {
        if isDirty { pending = action } else { action(self) }
    }

    func reset() {
        opened += 1
        current = nil
        draft = LetterDraft()
        saved = draft
    }

    func open(_ record: LetterRecord) {
        opened += 1
        current = record
        draft = record.draft
        saved = draft
        showArchive = false
    }

    func duplicate(_ record: LetterRecord) {
        opened += 1
        current = nil
        draft = record.draft
        draft.day = Day.today
        saved = nil
        showArchive = false
        message = "Copia pronta: modifica e salva"
    }

    /// `nil` se non c'è niente da salvare o non si è riusciti (lo dice un avviso).
    @discardableResult
    func save() async -> LetterRecord? {
        guard draft.canSave else { return current }
        if current != nil, !isDirty { return current }
        guard store.allowsWriting() else { return nil }
        let content = draft, editing = current, count = opened
        let record: LetterRecord
        if store.isLive {
            do {
                let row = try await Server.shared.object(editing == nil ? "POST" : "PATCH", "/api/communications" + (editing.map { "/\($0.id)" } ?? ""), content.json)
                guard let new = LetterRecord(row) else { throw ServerError.message("La comunicazione non è stata salvata.", status: 200) }
                record = LetterRecord(id: new.id, code: new.code, createdAt: new.createdAt, draft: content)
            } catch {
                Account.shared.notice = error.localizedDescription
                return nil
            }
        } else {
            let year = Calendar.current.component(.year, from: .now)
            let last = store.letters.filter { $0.code.hasPrefix("COM-\(year)-") }.compactMap { Int($0.code.suffix(3)) }.max() ?? 0
            record = LetterRecord(id: editing?.id ?? newID(), code: editing?.code ?? "COM-\(year)-" + String(format: "%03d", last + 1),
                                  createdAt: editing?.createdAt ?? .now, draft: content)
        }
        store.letters.removeAll { $0.id == record.id }
        store.letters.insert(record, at: 0)
        // Se intanto si è aperta un'altra lettera, quella resta sul tavolo.
        if count == opened {
            current = record
            saved = content
        }
        return record
    }

    func delete(_ record: LetterRecord) {
        guard store.allowsWriting() else { return }
        store.letters.removeAll { $0.id == record.id }
        store.send { try await Server.shared.send("DELETE", "/api/communications/\(record.id)") }
        if current?.id == record.id { reset() }
        message = "Comunicazione eliminata"
    }
}

/// L'azienda della dimostrazione.
enum SampleCompany {
    static let name = "Dieffe Ristrutturazioni"
    static let address = "Via degli Esempi 1, 10100 Torino"
    static let vat = "01234567890"
    static let phone = "011 555 0100"
    static let email = "info@esempio.it"
}

enum SampleLetters {
    private static func text(_ text: String, _ kind: LetterDoc.Kind = .text, bold: Bool = false) -> LetterDoc.Block {
        .init(paragraph: .init(kind: kind), spans: text.isEmpty ? [] : [.init(text: text, style: .init(bold: bold))])
    }

    private static func day(_ offset: Int) -> Date { Calendar.current.date(byAdding: .day, value: -offset, to: .now) ?? .now }

    static let all: [LetterRecord] = {
        var facade = LetterDraft(subject: "Avviso inizio lavori in facciata")
        facade.recipients = [LetterRecipient(.condomini, name: "Condominio Le Querce", address: "Via Roma 12\n10093 Collegno (TO)")]
        facade.day = Day.today - 6
        facade.signatory = "Il titolare"
        facade.body.blocks = [
            text("Gentili Condòmini,"),
            .init(spans: [.init(text: "vi informiamo che i lavori di rifacimento della facciata inizieranno "),
                          .init(text: "lunedì 11 gennaio 2027", style: .init(bold: true)),
                          .init(text: " e dureranno circa otto settimane.")]),
            text("Cosa vi chiediamo", .heading),
            text("Liberare i balconi da vasi, tende e arredi entro venerdì 8 gennaio.", .bullet),
            text("Tenere chiuse le finestre dalle 8 alle 17 nei giorni di lavaggio.", .bullet),
            text("Non parcheggiare lungo il lato di via Roma.", .bullet),
            text("Per ogni dubbio potete chiamarci: risponde sempre una persona del cantiere.", .quote),
            text("Cordiali saluti"),
        ]
        var closing = LetterDraft(subject: "Conferma fine lavori e consegna documenti")
        closing.recipients = [LetterRecipient(.cliente, name: "Luca Moretti", address: "Via Po 21\n10124 Torino (TO)")]
        closing.day = Day.today - 21
        closing.body.blocks = [text("Gentile Cliente,"), text("confermiamo la fine dei lavori. In allegato trova certificazioni e garanzie.")]
        var architect = LetterDraft(subject: "Richiesta sopralluogo congiunto")
        architect.recipients = [LetterRecipient(.architetto, name: "Paola Verdi"), LetterRecipient(.amministratore, name: "Studio Marini")]
        architect.day = Day.today - 40
        architect.hasStamp = false
        architect.signatory = "Thomas Addamo"
        architect.body.blocks = [text("Chiediamo la disponibilità per un sopralluogo congiunto sulla copertura.")]
        return [
            LetterRecord(id: "l3", code: "COM-2026-003", createdAt: day(6), draft: facade),
            LetterRecord(id: "l2", code: "COM-2026-002", createdAt: day(21), draft: closing),
            LetterRecord(id: "l1", code: "COM-2026-001", createdAt: day(40), draft: architect),
        ]
    }()
}
