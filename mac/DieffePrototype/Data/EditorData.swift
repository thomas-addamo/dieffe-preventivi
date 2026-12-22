import Foundation

// Il contenuto di un preventivo nell'editor: stessa forma di
// ios/Dieffe/Data/QuoteModels.swift (QuoteDetail, QuoteSection, QuoteItem,
// QuoteTotals), con dati finti. Nel passo vero si usa il pacchetto DieffeKit.

struct EditorQuote: Identifiable, Equatable {
    let id: String
    let code: String
    var title: String
    var status: QuoteStatus
    var clientName: String?
    var siteAddress: String
    var validUntil: Date?
    var vatRate: Double
    var discountType: DiscountType?
    var discountValue: Double
    var notes: String
    var paymentTerms: String
    /// Bloccato a mano dall'amministratore.
    var isLocked: Bool
    /// Sbloccato a mano un blocco automatico (inviato, rifiutato): vale finché non cambia lo stato.
    var lockOverride = false
    let isExtra: Bool
    let parentID: String?
    let authorName: String
    let createdAt: Date
    var publicLinkActive: Bool
    var sections: [EditorSection]
    /// Logistica di cantiere, da 1 (semplice) a 4 (serve il suolo pubblico).
    var logistics: Int?
    var survey: [SurveyNote]
    var surveyPhotos: Int = 0
    var signature: EditorSignature?

    /// Il contenuto di questo preventivo per una sua copia: bozza, senza firma,
    /// link e sopralluogo; sezioni e voci con id nuovi.
    func copied(as summary: QuoteSummary) -> EditorQuote {
        EditorQuote(id: summary.id, code: summary.code, title: summary.title, status: summary.status,
                    clientName: clientName, siteAddress: siteAddress, validUntil: nil, vatRate: vatRate,
                    discountType: discountType, discountValue: discountValue, notes: notes, paymentTerms: paymentTerms,
                    isLocked: false, isExtra: false, parentID: nil, authorName: summary.authorName,
                    createdAt: summary.createdAt, publicLinkActive: false,
                    sections: sections.map { $0.copied() }, survey: [])
    }

    var totals: EditorTotals { EditorTotals(self) }
    var lock: QuoteLockReason? { QuoteLockReason(self) }
}

struct EditorSignature: Equatable {
    let signerName: String
    let date: Date
    let accepted: Bool
}

/// Perché il preventivo è in sola lettura: stesse regole e stessi testi di
/// `src/lib/quote-lock.ts`. Nel prototipo manca «lavori conclusi» (serve il cantiere).
enum QuoteLockReason: Equatable {
    case admin, rejected, sent

    init?(_ quote: EditorQuote) {
        if quote.isLocked { self = .admin; return }
        if quote.lockOverride { return nil }
        switch quote.status {
        case .rejected: self = .rejected
        case .sent: self = .sent
        default: return nil
        }
    }

    var title: String {
        switch self {
        case .admin: "Bloccato dall'amministratore"
        case .rejected: "Preventivo rifiutato"
        case .sent: "Preventivo inviato"
        }
    }

    var message: String {
        switch self {
        case .admin: "Il preventivo è in sola lettura. Solo un amministratore può sbloccarlo."
        case .rejected: "Il preventivo rifiutato è in sola lettura. Solo un amministratore può sbloccarlo."
        case .sent: "È già stato inviato al cliente, quindi è bloccato per evitare modifiche per sbaglio. Puoi sbloccarlo tu."
        }
    }
}

/// Logistica di cantiere: stessi livelli ed etichette di `src/lib/sites/logistics.ts`.
struct SiteLogistics: Identifiable {
    let id: Int
    let title: String
    let detail: String

    static let all = [
        SiteLogistics(id: 1, title: "Semplice", detail: "Cortile raggiungibile comodamente dal passo carraio: si può montare il montacarico ed entrare con il camion con gru."),
        SiteLogistics(id: 2, title: "Intermedia", detail: "Si arriva al cortile interno con una o più manovre."),
        SiteLogistics(id: 3, title: "Difficile", detail: "Accesso solo con mezzi di piccole dimensioni."),
        SiteLogistics(id: 4, title: "Accesso impossibile", detail: "Serve il permesso di occupazione del suolo pubblico."),
    ]
}

enum DiscountType: String, CaseIterable, Identifiable {
    case percent, fixed
    var id: String { rawValue }
    var label: String { self == .percent ? "Percentuale" : "Importo fisso" }
}

struct EditorSection: Identifiable, Equatable {
    let id: String
    var code: String
    var title: String
    /// Nota di sezione, in corsivo sotto il titolo.
    var note = ""
    var isOptional = false
    var isOptionalIncluded = false
    var lumpSum = false
    var lumpSumPrice: Double = 0
    var items: [EditorItem]

    var total: Double { lumpSum ? lumpSumPrice : items.reduce(0) { $0 + $1.total } }

    /// «B.2»: lettera della sezione e posto della voce.
    func number(of item: EditorItem) -> String { "\(code).\((items.firstIndex { $0.id == item.id } ?? 0) + 1)" }

    func copied() -> EditorSection {
        EditorSection(id: UUID().uuidString, code: code, title: title, note: note, isOptional: isOptional,
                      isOptionalIncluded: isOptionalIncluded, lumpSum: lumpSum, lumpSumPrice: lumpSumPrice,
                      items: items.map { $0.copied() })
    }

    static func new(code: String, optional: Bool = false) -> EditorSection {
        EditorSection(id: UUID().uuidString, code: code, title: optional ? "Nuova sezione opzionale" : "Nuova sezione",
                      isOptional: optional, items: [])
    }
}

struct EditorItem: Identifiable, Equatable {
    let id: String
    var description: String
    var unit: String
    var quantity: Double
    var unitPrice: Double
    var discount: Double = 0
    var photos = 0

    var total: Double {
        let subtotal = quantity * unitPrice
        return subtotal - subtotal * (discount / 100)
    }

    func copied() -> EditorItem {
        EditorItem(id: UUID().uuidString, description: description, unit: unit, quantity: quantity,
                   unitPrice: unitPrice, discount: discount, photos: photos)
    }

    static func new() -> EditorItem {
        EditorItem(id: UUID().uuidString, description: "", unit: "n°", quantity: 1, unitPrice: 0)
    }
}

struct SurveyNote: Identifiable, Equatable {
    let id: String
    var text: String
    var author: String
    var date: Date
}

struct EditorTotals: Equatable {
    let baseSubtotal: Double
    let optionalIncluded: Double
    let subtotal: Double
    let discountAmount: Double
    let taxable: Double
    let vat: Double
    let total: Double

    init(_ quote: EditorQuote) {
        baseSubtotal = quote.sections.filter { !$0.isOptional }.reduce(0) { $0 + $1.total }
        optionalIncluded = quote.sections.filter { $0.isOptional && $0.isOptionalIncluded }.reduce(0) { $0 + $1.total }
        subtotal = baseSubtotal + optionalIncluded
        switch quote.discountType {
        case .percent: discountAmount = subtotal * quote.discountValue / 100
        case .fixed: discountAmount = quote.discountValue
        case nil: discountAmount = 0
        }
        taxable = subtotal - discountAmount
        vat = taxable * quote.vatRate / 100
        total = taxable + vat
    }
}

enum QuoteOptions {
    static let units = ["mq", "ml", "mc", "kg", "n°", "h", "a corpo", "vs.carico"]
    static let vatRates: [(Double, String)] = [(0, "Esente (0%)"), (4, "Ridotta (4%)"),
                                               (10, "Agevolata (10%)"), (22, "Ordinaria (22%)")]
    static let paymentTerms = [
        "30% all'accettazione del preventivo, 40% a metà lavori, 30% alla consegna",
        "50% inizio lavori, 50% fine lavori",
        "20% inizio lavori, 30% al primo SAL, 30% al secondo SAL, 20% fine lavori",
        "Pagamento in un'unica soluzione alla consegna",
        "Bonifico bancario a 30 giorni dalla fattura",
    ]
    static let sectionCodes = (65...90).map { String(UnicodeScalar($0)!) }
    static let clients = ["Agriturismo Il Poggio", "Anna Galli", "Condominio Le Querce", "Famiglia Bianchi",
                          "Giulia Conti", "Logistica Est", "Luca Moretti", "Marco Rossi", "Studio Marini", "Villa Ferri"]

    static func vatLabel(_ rate: Double) -> String {
        vatRates.first { $0.0 == rate }?.1 ?? "\(rate.formatted())%"
    }
}

struct PriceListEntry: Identifiable, Hashable {
    let id: String
    let category: String
    let description: String
    let unit: String
    let price: Double
}

/// Listino finto per la ricerca ⌘L.
enum SamplePriceList {
    static let entries: [PriceListEntry] = [
        .init(id: "l1", category: "Demolizioni", description: "Demolizione di pavimento e rivestimento, con trasporto in discarica", unit: "mq", price: 32),
        .init(id: "l2", category: "Demolizioni", description: "Demolizione di tramezzo in laterizio fino a 12 cm", unit: "mq", price: 28),
        .init(id: "l3", category: "Murature", description: "Tramezzo in cartongesso a doppia lastra con isolante", unit: "mq", price: 58),
        .init(id: "l4", category: "Murature", description: "Intonaco civile per interni, a due mani", unit: "mq", price: 24),
        .init(id: "l5", category: "Pavimenti", description: "Massetto sabbia e cemento, spessore 5 cm", unit: "mq", price: 26),
        .init(id: "l6", category: "Pavimenti", description: "Posa di gres porcellanato con colla e fughe", unit: "mq", price: 45),
        .init(id: "l7", category: "Pavimenti", description: "Posa di battiscopa in legno o gres", unit: "ml", price: 9),
        .init(id: "l8", category: "Idraulica", description: "Punto acqua completo di adduzione e scarico", unit: "n°", price: 180),
        .init(id: "l9", category: "Idraulica", description: "Montaggio di sanitario sospeso con cassetta a incasso", unit: "n°", price: 220),
        .init(id: "l10", category: "Elettrico", description: "Punto luce o presa, completo di placca", unit: "n°", price: 85),
        .init(id: "l11", category: "Tinteggiatura", description: "Tinteggiatura con idropittura traspirante, due mani", unit: "mq", price: 8.5),
        .init(id: "l12", category: "Generale", description: "Operaio specializzato", unit: "h", price: 38),
    ]
}

/// Dati finti: il bagno Bianchi (q1) è scritto per intero, gli altri preventivi
/// hanno sezioni inventate che tornano col loro totale.
enum SampleQuotes {
    private static func item(_ description: String, _ unit: String, _ quantity: Double, _ price: Double,
                             discount: Double = 0, photos: Int = 0) -> EditorItem {
        EditorItem(id: UUID().uuidString, description: description, unit: unit, quantity: quantity,
                   unitPrice: price, discount: discount, photos: photos)
    }

    static func detail(for summary: QuoteSummary) -> EditorQuote {
        let sections = summary.id == "q1" ? bathroom
            : summary.total == 0 ? [EditorSection.new(code: "A")] : generic(total: summary.total)
        // Un extra appena creato riprende cliente, cantiere e IVA, ma non le note (come il server).
        let isNewExtra = summary.isExtra && summary.total == 0
        let isBathroom = summary.id == "q1" || summary.parentID == "q1"
        return EditorQuote(
            id: summary.id, code: summary.code, title: summary.title, status: summary.status,
            clientName: summary.clientName,
            siteAddress: isBathroom ? "Via Garibaldi 14, Torino (TO)" : "Corso Francia 88, Rivoli (TO)",
            validUntil: summary.status == .draft ? nil : Calendar.current.date(byAdding: .day, value: 30, to: summary.createdAt),
            vatRate: 10, discountType: nil, discountValue: 0,
            notes: isNewExtra ? "" : "Possibilità di portare in detrazione la spesa al 50% in 10 anni.\nNon sono compresi piastrelle, sanitari e rubinetteria, scelti dal cliente.",
            paymentTerms: QuoteOptions.paymentTerms[0],
            isLocked: false,
            isExtra: summary.isExtra, parentID: summary.parentID,
            authorName: summary.authorName, createdAt: summary.createdAt,
            publicLinkActive: summary.publicLinkActive,
            sections: sections,
            logistics: summary.id == "q1" ? 2 : nil,
            survey: summary.id == "q1" ? bathroomSurvey : [],
            surveyPhotos: summary.id == "q1" ? 4 : 0,
            signature: summary.status == .accepted
                ? EditorSignature(signerName: summary.clientName ?? "Cliente", date: summary.updatedAt, accepted: true) : nil)
    }

    static let bathroom: [EditorSection] = [
        EditorSection(id: "s1", code: "A", title: "Demolizioni e smaltimento", items: [
            item("Smontaggio di sanitari, vasca da bagno, mobile e box doccia, con smaltimento in ecocentro", "a corpo", 1, 650),
            item("Demolizione di pavimento e rivestimento esistenti, carico e trasporto in discarica dei materiali di risulta", "mq", 24, 32, photos: 2),
            item("Rimozione del vecchio massetto fino al solaio", "mq", 7.5, 28),
        ]),
        EditorSection(id: "s2", code: "B", title: "Impianto idraulico",
                      note: "Sanitari e rubinetteria scelti e forniti dal cliente.", items: [
            item("**Rifacimento completo** dell'impianto di adduzione e scarico:\n- tubazioni in multistrato coibentato\n- collettore con *valvole di chiusura* per ogni utenza", "a corpo", 1, 2_400),
            item("Predisposizione per doccia filo pavimento con canalina lineare", "n°", 1, 480),
            item("Allacci e montaggio di sanitari sospesi e rubinetteria fornita dal cliente", "n°", 4, 95),
        ]),
        EditorSection(id: "s3", code: "C", title: "Impianto elettrico", items: [
            item("Nuovi punti luce e prese a norma, linea dedicata per lo scaldasalviette", "n°", 6, 85),
            item("Faretti a incasso nel controsoffitto", "n°", 4, 60, discount: 10),
        ]),
        EditorSection(id: "s4", code: "D", title: "Massetti, pavimenti e rivestimenti", items: [
            item("Massetto alleggerito con pendenze per la doccia", "mq", 7.5, 38),
            item("Posa di pavimento e rivestimento in gres porcellanato fornito dal cliente, fino a 2,40 m", "mq", 31.5, 45),
            item("Impermeabilizzazione del piatto doccia con guaina liquida e bandella", "a corpo", 1, 320),
        ]),
        EditorSection(id: "s5", code: "E", title: "Controsoffitto in cartongesso", isOptional: true, items: [
            item("Controsoffitto in cartongesso idrorepellente con botola d'ispezione", "mq", 7.5, 55),
        ]),
    ]

    static let bathroomSurvey: [SurveyNote] = [
        SurveyNote(id: "n1", text: "Solaio in buono stato, sotto il massetto non ci sono tubazioni del vicino.",
                   author: "Thomas", date: Calendar.current.date(byAdding: .day, value: -3, to: .now)!),
        SurveyNote(id: "n2", text: "Accesso dal cortile: il montacarichi va sul balcone. Chiedere al condominio il permesso.",
                   author: "Davide", date: Calendar.current.date(byAdding: .day, value: -3, to: .now)!),
        SurveyNote(id: "n3", text: "Il cliente vuole la doccia al posto della vasca, lato finestra.",
                   author: "Thomas", date: Calendar.current.date(byAdding: .day, value: -2, to: .now)!),
    ]

    /// Tre sezioni con importi tondi che sommano al totale dell'elenco.
    private static func generic(total: Double) -> [EditorSection] {
        let a = (total * 0.25).rounded()
        let b = (total * 0.45).rounded()
        let c = total - a - b
        return [
            EditorSection(id: UUID().uuidString, code: "A", title: "Opere preliminari", items: [
                item("Allestimento del cantiere, protezioni e pulizia finale", "a corpo", 1, (a * 0.4).rounded()),
                item("Demolizioni e rimozioni, con trasporto in discarica", "a corpo", 1, a - (a * 0.4).rounded()),
            ]),
            EditorSection(id: UUID().uuidString, code: "B", title: "Lavori principali", items: [
                item("Fornitura e posa dei materiali come da sopralluogo", "a corpo", 1, b),
            ]),
            EditorSection(id: UUID().uuidString, code: "C", title: "Finiture", items: [
                item("Finiture, assistenza agli impianti e piccole opere murarie", "a corpo", 1, c),
            ]),
        ]
    }
}

// MARK: - Assistente (risposte inventate)

enum AssistantSamples {
    static let questions = [
        "Quanto ho fatto pagare l'ultimo cappotto termico?",
        "Che prezzi ho usato per la tinteggiatura?",
        "Come calcolo il fabbisogno di piastrelle per un bagno?",
        "Qual è il costo medio della posa parquet?",
    ]

    private static let answers = [
        questions[0]: "L'ultimo cappotto è a **78,00 € al mq**, con pannelli in EPS da 12 cm.\n- Superficie: 240 mq\n- Ponteggio a parte: 14,00 € al mq\n- Totale della voce: 18.720,00 €",
        questions[1]: "Negli ultimi preventivi hai usato due prezzi:\n- **8,50 € al mq** per pareti e soffitti, due mani\n- **11,00 € al mq** con stuccatura e carteggiatura\nIn questo preventivo la tinteggiatura non c'è ancora.",
        questions[2]: "Si fa in tre passi:\n1. **Pavimento:** lunghezza per larghezza\n2. **Pareti:** perimetro per altezza del rivestimento, meno porta e finestra\n3. **Scarto:** aggiungi il 10%, o il 15% con posa in diagonale\nPer un bagno di 2 × 3 m rivestito fino a 2,20 m servono circa **28 mq**, scarto compreso.",
        questions[3]: "In media **32,00 € al mq** per la sola posa. Si va da 26,00 € per il flottante a 38,00 € per la posa incollata a spina.",
    ]

    static func answer(to question: String) -> String {
        (answers[question] ?? "Con i dati veri cercherò la risposta nei tuoi preventivi e nel listino.") + "\n*Risposta di prova del prototipo.*"
    }
}
