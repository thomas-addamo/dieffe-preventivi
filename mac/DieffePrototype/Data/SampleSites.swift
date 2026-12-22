import AppKit

/// Cantieri finti, agganciati ai preventivi finti. Le date partono sempre da
/// oggi, così ogni stato (in ritardo, a rischio, in tempo…) si vede sempre.
enum SampleSites {
    private enum Pace { case late, atRisk, onTrack, completed(daysAgo: Int), toPlan }

    private static let today = Day.today

    // MARK: Nuovi

    /// Il cantiere di un preventivo appena inviato: ancora senza fasi.
    static func new(for quote: QuoteSummary, client: ClientRecord?) -> SiteRecord {
        SiteRecord(id: DataStore.siteID(for: quote.id), quoteID: quote.id, name: quote.title, address: client?.address)
    }

    /// Quello che nell'app vera fa l'IA all'accettazione: fasi, SAL e costo al giorno.
    static func prepare(_ site: inout SiteRecord, total: Double) {
        site.isPrepared = true
        site.phases = phases([("Allestimento e preparazione", 0.15, 2), ("Lavorazioni principali", 0.6, 10), ("Finiture e pulizia", 0.25, 4)], total)
        site.milestones = milestones(site.quoteID, 30, (40, 1), 30)
        site.milestones[0].reachedOn = today
        site.dailyCost = 380
        site.isDailyCostSuggested = true
        site.settle()
    }

    // MARK: Esempi

    static let all: [SiteRecord] = {
        [
            make("q11", (45.0668, 7.6951), .late, done: 3,
                 [("Demolizioni e smaltimento", 0.1, 5), ("Tracce e impianto elettrico", 0.16, 6), ("Impianto idraulico e bagno", 0.2, 8),
                  ("Massetti", 0.1, 4), ("Pavimenti e rivestimenti", 0.22, 9), ("Balcone e soglie in pietra", 0.08, 4), ("Tinteggiatura e porte", 0.14, 6)],
                 middle: 2, cost: 420, penalty: 50) { site in
                site.phases[3].note = "Il massettista ha spostato la data due volte: chiedere conferma scritta."
                site.milestones[0].paidOn = today - 24
                site.milestones[0].invoicedOn = today - 32
                site.milestones[0].invoiceNumber = "112/2026"
                site.milestones.append(SiteMilestone(id: "m-e1", quoteID: "q18", label: "Extra balcone e soglie", percent: 100, trigger: .manual))
                site.events = [
                    event(1, .work, "Il massettista fa i sottofondi", "Ditta Fondi Srl, arrivano alle 7.30"),
                    event(3, .delivery, "Consegna gres per la zona giorno", "28 scatole, serve il montacarichi"),
                    event(6, .publicSpace, "Scade il permesso per il cassone in via Po", nil),
                    event(-9, .survey, "Sopralluogo con il cliente", "Scelte le soglie in pietra di Luserna"),
                ]
                site.notes = [
                    note(1, "Umidità del vecchio sottofondo ancora alta vicino alla portafinestra: aspettare prima del massetto.", "Davide"),
                    note(6, "Finito il bagno, prova di tenuta dell'impianto fatta insieme al cliente. Tutto a posto.", "Thomas"),
                    note(12, "Il cliente chiede due prese in più in cucina: preparare un extra.", "Davide", edited: true),
                ]
                site.advice = [
                    .init(title: "Recupera il ritardo sui massetti", body: "La fase è ferma da più di una settimana. Se il massettista non conferma per domani, conviene chiamarne un altro: ogni giorno costa 470 €.", priority: .high),
                    .init(title: "Fattura il SAL dell'impianto idraulico", body: "La fase è finita e il pagamento collegato non è ancora stato fatturato.", priority: .high),
                    .init(title: "Rinnova il permesso del cassone", body: "Scade tra 6 giorni e i lavori non saranno finiti: la richiesta al Comune va fatta almeno tre giorni prima.", priority: .medium),
                ]
                site.photos = photos(["Demolizioni finite", "Tracce in cucina", nil, "Collettore nuovo", "Bagno, prima delle piastrelle", "Prova di tenuta"],
                                     phases: [0, 1, 1, 2, 2, 2], in: site)
                site.documents = [
                    document("Permesso occupazione suolo via Po.pdf", 412_000, 34, "Thomas"),
                    document("Pianta definitiva.pdf", 2_860_000, 38, "Davide"),
                    document("Contratto firmato.pdf", 1_240_000, 35, "Thomas"),
                ]
            },
            make("q8", (45.0726, 7.6769), .atRisk, done: 2,
                 [("Tracce e scatole", 0.2, 3), ("Tubi e cavi", 0.3, 4), ("Quadro elettrico", 0.2, 3), ("Prese, luci e collaudo", 0.3, 4)],
                 middle: 1, cost: 310) { site in
                site.milestones[0].invoicedOn = today - 12
                site.milestones[0].paidOn = today - 6
                site.milestones[0].invoiceNumber = "118/2026"
                site.milestones[1].invoicedOn = today - 1
                site.milestones[1].invoiceNumber = "121/2026"
                site.events = [event(2, .work, "L'elettricista monta il quadro", nil), event(9, .deadline, "Dichiarazione di conformità", "Da consegnare al cliente")]
                site.notes = [note(2, "Portineria avvisata: si possono usare trapano e scanalatore solo dalle 9 alle 12.", "Thomas")]
                site.advice = [.init(title: "Prenota il collaudo", body: "Mancano due fasi: fissare ora il collaudo evita di perdere giorni alla fine.", priority: .medium)]
                site.photos = photos(["Tracce in corridoio", "Scatole nuove"], phases: [0, 1], in: site)
            },
            make("q12", (45.0413, 7.7722), .onTrack, done: 3,
                 [("Smontaggio del vecchio impianto", 0.12, 2), ("Nuova caldaia e canna fumaria", 0.4, 4), ("Tubazioni e valvole", 0.2, 3), ("Posa dei radiatori e collaudo", 0.28, 5)],
                 middle: 1, cost: 290) { site in
                site.milestones[0].invoicedOn = today - 40
                site.milestones[0].paidOn = today - 28
                site.milestones[0].invoiceNumber = "104/2026"
                let thursday = today + (3 - Day.weekday(today) + 7) % 7
                site.events = [event(thursday - today, .delivery, "Consegna dei radiatori", "12 pezzi, chiamare quando il corriere è in zona")]
                site.advice = [.init(title: "Fattura il SAL della caldaia", body: "La caldaia è montata: il 40% si può già fatturare.", priority: .high)]
                site.photos = photos(["Caldaia montata", nil, "Collettori"], phases: [1, 1, 2], in: site)
            },
            make("q6", (45.0829, 7.6636), .onTrack, done: 1,
                 [("Rimozione della vecchia guaina", 0.25, 2), ("Nuova guaina e bandelle", 0.45, 4), ("Massetto e pendenze", 0.3, 3)],
                 middle: 1, cost: 350) { site in
                site.milestones[0].invoicedOn = today - 7
                site.milestones[0].invoiceNumber = "120/2026"
                site.events = [event(4, .work, "Posa della guaina", "Solo se non piove")]
                site.advice = [.init(title: "Attenzione alla pioggia", body: "Tra due giorni sono previsti 9 mm: meglio posare la guaina prima, o coprire tutto con i teli.", priority: .high)]
                site.weather = [(9, 0), (8, 0.4), (6, 9), (7, 3.2), (10, 0), (11, 0), (9, 0)].enumerated().map {
                    SiteWeather(day: today + $0.offset, high: $0.element.0, rain: $0.element.1)
                }
            },
            make("q3", (45.0705, 7.5169), .toPlan, done: 0,
                 [("Demolizione del tramezzo", 0.14, 2), ("Impianti della cucina", 0.26, 5), ("Pavimento e rasature", 0.34, 6), ("Montaggio cucina e finiture", 0.26, 4)],
                 middle: 1, cost: 380) { site in
                site.milestones[0].reachedOn = today - 3
                site.advice = [.init(title: "Fissa la data di inizio", body: "Senza una data le fasi non entrano nel calendario e non si può misurare un ritardo.", priority: .medium)]
            },
            make("q2", (45.0868, 7.5741), nil) { site in
                site.events = [event(5, .publicSpace, "Chiedere il preventivo per il ponteggio su strada", "Comune di Collegno, ufficio viabilità")]
            },
            make("q5", (45.0402, 7.7741), nil),
            make("q10", nil, nil),
            make("q13", (44.9004, 8.2064), .completed(daysAgo: 18), done: 4,
                 [("Ponteggio", 0.1, 3), ("Rimozione della vecchia copertura", 0.2, 5), ("Struttura in lamellare", 0.5, 10), ("Manto e lattoneria", 0.2, 6)], middle: 2, cost: 520),
            make("q14", nil, .completed(daysAgo: 44), done: 3,
                 [("Demolizioni", 0.15, 2), ("Impianti e sanitari", 0.5, 6), ("Rivestimenti", 0.35, 5)], middle: 1, cost: 300),
            make("q16", (45.1102, 7.7391), .completed(daysAgo: 91), done: 2,
                 [("Preparazione del fondo", 0.35, 6), ("Massetti", 0.65, 9)], middle: 0, cost: 610),
            make("q7", nil, nil),
        ]
    }()

    // MARK: Come si costruiscono

    private static func make(_ quoteID: String, _ place: (Double, Double)?, _ pace: Pace?, done: Int = 0,
                             _ plan: [(String, Double, Int)] = [], middle: Int = 0, cost: Double? = nil, penalty: Double? = nil,
                             _ more: (inout SiteRecord) -> Void = { _ in }) -> SiteRecord {
        let quote = SampleData.quotes.first { $0.id == quoteID }!
        var site = new(for: quote, client: SampleClients.all.first { $0.name == quote.clientName })
        site.latitude = place?.0
        site.longitude = place?.1
        guard let pace else {
            more(&site)
            return site
        }
        site.isPrepared = true
        site.phases = phases(plan, quote.total)
        site.milestones = milestones(quoteID, 30, (40, middle), 30)
        site.milestones[0].reachedOn = Day.of(quote.updatedAt)
        site.dailyCost = cost
        site.isDailyCostSuggested = penalty == nil
        site.penaltyPerDay = penalty
        for index in 0..<done { site.phases[index].doneOn = today }

        switch pace {
        case .toPlan: break
        case .completed(let ago):
            site.start = Day.nextWorkday(today - ago - site.workdays * 7 / 5 - 4)
        case .late: site.start = start(site, quote) { $0 >= 9 }
        case .atRisk: site.start = start(site, quote) { $0 >= 2 }
        case .onTrack: site.start = start(site, quote) { $0 >= 1 }.map { Day.nextWorkday($0 + 1) }
        }
        site.plannedEnd = site.suggestedEnd(from: site.start)
        site.settle()
        // Le fasi fatte finiscono quando dovevano, o qualche giorno dopo se si è in ritardo.
        let slip = if case .late = pace { 4 } else { 0 }
        for index in 0..<done { site.phases[index].doneOn = min(today - 1, (site.phases[index].end ?? today) + slip) }
        if case .completed(let ago) = pace {
            site.completedOn = today - ago
            for index in site.milestones.indices {
                site.milestones[index].reachedOn = today - ago - 2
                site.milestones[index].invoicedOn = today - ago
                site.milestones[index].paidOn = today - ago + 12
            }
        }
        more(&site)
        site.settle()
        return site
    }

    /// Il giorno di inizio più vicino a oggi con cui il ritardo è quello voluto.
    private static func start(_ site: SiteRecord, _ quote: QuoteSummary, where delay: (Int) -> Bool) -> Int? {
        for ago in 1...200 where Day.isWorkday(today - ago) {
            var trial = site
            trial.start = today - ago
            trial.plannedEnd = trial.suggestedEnd(from: trial.start)
            trial.settle()
            if delay(SiteEntry(trial, quotes: [quote], client: nil, today: today).metrics.delayDays) { return trial.start }
        }
        return nil
    }

    private static func phases(_ plan: [(String, Double, Int)], _ total: Double) -> [SitePhase] {
        plan.enumerated().map { index, phase in
            SitePhase(id: "f\(index + 1)", title: phase.0, weight: (total * phase.1).rounded(), days: phase.2)
        }
    }

    private static func milestones(_ quoteID: String, _ first: Double, _ middle: (Double, Int), _ last: Double) -> [SiteMilestone] {
        [.init(id: "m1", quoteID: quoteID, label: "Acconto alla conferma", percent: first, trigger: .accept),
         .init(id: "m2", quoteID: quoteID, label: "A metà lavori", percent: middle.0, trigger: .phase("f\(middle.1 + 1)")),
         .init(id: "m3", quoteID: quoteID, label: "Saldo a fine lavori", percent: last, trigger: .end)]
    }

    private static func event(_ inDays: Int, _ kind: SiteEvent.Kind, _ title: String, _ notes: String?) -> SiteEvent {
        SiteEvent(id: UUID().uuidString, day: Day.nextWorkday(today + inDays), kind: kind, title: title, notes: notes)
    }

    private static func ago(_ days: Int) -> Date { Calendar.current.date(byAdding: .day, value: -days, to: .now)! }

    private static func note(_ days: Int, _ text: String, _ author: String, edited: Bool = false) -> SiteNote {
        SiteNote(id: UUID().uuidString, text: text, author: author, date: ago(days), isEdited: edited)
    }

    private static func photos(_ captions: [String?], phases: [Int], in site: SiteRecord) -> [SitePhoto] {
        zip(captions, phases).enumerated().map { index, photo in
            SitePhoto(id: UUID().uuidString, caption: photo.0, phaseID: site.phases[photo.1].id,
                      author: index.isMultiple(of: 2) ? "Davide" : "Thomas", date: ago((captions.count - index) * 3))
        }
        .reversed()
    }

    private static func document(_ name: String, _ bytes: Int, _ days: Int, _ author: String) -> SiteDocument {
        SiteDocument(id: UUID().uuidString, name: name, bytes: bytes, author: author, date: ago(days))
    }

    /// I documenti finti non hanno un file: una pagina con il nome, per provare l'anteprima.
    static func placeholderPDF(_ document: SiteDocument) -> URL? {
        let url = URL.temporaryDirectory.appending(path: "dieffe-\(document.id)/\(document.name)")
        if FileManager.default.fileExists(atPath: url.path) { return url }
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        var page = CGRect(x: 0, y: 0, width: 595, height: 842)
        guard let context = CGContext(url as CFURL, mediaBox: &page, nil) else { return nil }
        context.beginPDFPage(nil)
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
        (document.name as NSString).draw(at: CGPoint(x: 56, y: 760), withAttributes: [.font: NSFont.systemFont(ofSize: 20, weight: .semibold)])
        ("Documento di prova: nell'app vera qui c'è il PDF caricato." as NSString)
            .draw(at: CGPoint(x: 56, y: 730), withAttributes: [.font: NSFont.systemFont(ofSize: 13), .foregroundColor: NSColor.gray])
        NSGraphicsContext.current = nil
        context.endPDFPage()
        context.closePDF()
        return url
    }
}
