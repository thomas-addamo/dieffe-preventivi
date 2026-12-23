import SwiftUI

// I cantieri: gli stessi dati e gli stessi calcoli di oggi
// (`src/lib/sites/metrics.ts`), così i numeri coincidono con sito e iPhone.

// MARK: - Giorni

/// Giorni di calendario contati come numeri interi: si sommano e si
/// confrontano senza ore né fusi. Festività e giorni lavorativi italiani.
enum Day {
    private static let utc: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }()
    private static let seconds = 86_400.0
    private static let italian = Locale(identifier: "it_IT")

    static var today: Int { of(.now) }

    static func of(_ date: Date) -> Int {
        Int((date.timeIntervalSince1970 + Double(TimeZone.current.secondsFromGMT(for: date))) / seconds)
    }

    /// Mezzogiorno di quel giorno, per i selettori di data del Mac.
    static func date(_ day: Int) -> Date {
        let noon = Double(day) * seconds + seconds / 2
        return Date(timeIntervalSince1970: noon - Double(TimeZone.current.secondsFromGMT(for: Date(timeIntervalSince1970: noon))))
    }

    static func parts(_ day: Int) -> DateComponents {
        utc.dateComponents([.year, .month, .day], from: Date(timeIntervalSince1970: Double(day) * seconds))
    }

    static func make(year: Int, month: Int, day: Int) -> Int {
        Int(utc.date(from: DateComponents(year: year, month: month, day: day))!.timeIntervalSince1970 / seconds)
    }

    /// 0 = lunedì … 6 = domenica.
    static func weekday(_ day: Int) -> Int { (day + 3) % 7 }
    static func isWeekend(_ day: Int) -> Bool { weekday(day) >= 5 }

    /// «12 gen»
    static func short(_ day: Int?) -> String {
        guard let day else { return "—" }
        return date(day).formatted(.dateTime.day().month(.abbreviated).locale(italian))
    }

    /// «12 gennaio 2027»
    static func long(_ day: Int) -> String {
        date(day).formatted(.dateTime.day().month(.wide).year().locale(italian))
    }

    static func count(_ days: Int) -> String { Format.count(days, "giorno", "giorni") }

    private static let fixedHolidays: Set<Int> = [101, 106, 425, 501, 602, 815, 1101, 1208, 1225, 1226]

    static func isHoliday(_ day: Int) -> Bool {
        let parts = parts(day)
        guard let year = parts.year, let month = parts.month, let number = parts.day else { return false }
        if fixedHolidays.contains(month * 100 + number) { return true }
        return (3...4).contains(month) && day == easter(year) + 1
    }

    /// Domenica di Pasqua (algoritmo di Meeus/Butcher).
    private static func easter(_ year: Int) -> Int {
        let a = year % 19, b = year / 100, c = year % 100
        let d = b / 4, e = b % 4, f = (b + 8) / 25, g = (b - f + 1) / 3
        let h = (19 * a + b - d - g + 15) % 30
        let i = c / 4, k = c % 4, l = (32 + 2 * e + 2 * i - h - k) % 7
        let m = (a + 11 * h + 22 * l) / 451
        return make(year: year, month: (h + l - 7 * m + 114) / 31, day: (h + l - 7 * m + 114) % 31 + 1)
    }

    static func isWorkday(_ day: Int) -> Bool { !isWeekend(day) && !isHoliday(day) }

    static func addWorkdays(_ day: Int, _ workdays: Int) -> Int {
        var day = day, left = max(0, workdays)
        while left > 0 {
            day += 1
            if isWorkday(day) { left -= 1 }
        }
        return day
    }

    static func nextWorkday(_ day: Int) -> Int {
        var day = day
        while !isWorkday(day) { day += 1 }
        return day
    }
}

// MARK: - Dati

/// Come sta andando: gli stessi colori ed etichette di sito e iPhone.
enum SiteHealth: Int, CaseIterable, Hashable {
    // L'ordine è quello dell'elenco: prima ciò che richiede attenzione.
    case late, atRisk, onTrack, notStarted, done, pending

    var label: String {
        switch self {
        case .late: "In ritardo"
        case .atRisk: "A rischio"
        case .onTrack: "In tempo"
        case .notStarted: "Da avviare"
        case .done: "Completato"
        case .pending: "In attesa"
        }
    }

    /// Per pallini, barre e segnaposto.
    var color: Color {
        switch self {
        case .late: Color(hex: 0xEF4444)
        case .atRisk: Color(hex: 0xF59E0B)
        case .onTrack: Color(hex: 0x10B981)
        case .notStarted: Color(hex: 0x3B82F6)
        case .done: Color(hex: 0x8B5CF6)
        case .pending: Color(hex: 0x94A3B8)
        }
    }

    /// Per le scritte: più scuro nel chiaro e più chiaro nello scuro, o non si legge.
    var ink: Color {
        switch self {
        case .late: .adaptive(light: 0xC81E1E, dark: 0xF98080)
        case .atRisk: Theme.extraInk
        case .onTrack: .adaptive(light: 0x047857, dark: 0x4ADEA8)
        case .notStarted: .adaptive(light: 0x1D4ED8, dark: 0x8DB6FF)
        case .done: .adaptive(light: 0x6D28D9, dark: 0xB9A2FF)
        case .pending: .adaptive(light: 0x526072, dark: 0xAAB6C6)
        }
    }
}

struct SitePhase: Identifiable, Hashable, Sendable {
    let id: String
    var title: String
    /// Importo della fase: pesa quanto vale.
    var weight: Double
    var days: Int?
    var start: Int?
    var end: Int?
    var doneOn: Int?
    var note: String?
    var isManual = false
}

struct SiteMilestone: Identifiable, Hashable, Sendable {
    enum Trigger: Hashable, Sendable {
        case accept, start, end, manual
        case phase(String)
    }

    let id: String
    var quoteID: String?
    var label: String
    var percent: Double?
    var amount: Double?
    var trigger: Trigger
    var reachedOn: Int?
    var invoicedOn: Int?
    var paidOn: Int?
    var invoiceNumber: String?
}

struct SiteEvent: Identifiable, Hashable, Sendable {
    enum Kind: String, CaseIterable, Identifiable, Sendable {
        // I nomi sul server.
        case publicSpace = "suolo_pubblico", work = "intervento", delivery = "consegna", survey = "sopralluogo", deadline = "scadenza", other = "altro"
        var id: String { rawValue }

        var label: String {
            switch self {
            case .publicSpace: "Suolo pubblico"
            case .work: "Intervento ditta"
            case .delivery: "Consegna materiali"
            case .survey: "Sopralluogo"
            case .deadline: "Scadenza"
            case .other: "Altro"
            }
        }

        var symbol: String {
            switch self {
            case .publicSpace: "road.lanes"
            case .work: "hammer.fill"
            case .delivery: "shippingbox.fill"
            case .survey: "list.clipboard.fill"
            case .deadline: "exclamationmark.triangle.fill"
            case .other: "calendar"
            }
        }

        var color: Color {
            switch self {
            case .publicSpace: Color(hex: 0xD97706)
            case .work: Color(hex: 0x3B82F6)
            case .delivery: Color(hex: 0x0E9F6E)
            case .survey: Color(hex: 0x8B5CF6)
            case .deadline: Color(hex: 0xEF4444)
            case .other: Color(hex: 0x64748B)
            }
        }
    }

    let id: String
    var day: Int
    var endDay: Int?
    var kind: Kind
    var title: String
    var notes: String?

    var lastDay: Int { endDay ?? day }
    func covers(_ other: Int) -> Bool { (day...max(day, lastDay)).contains(other) }
}

struct SiteNote: Identifiable, Hashable, Sendable {
    let id: String
    var text: String
    let author: String
    let date: Date
    var isEdited = false
    /// Scritta al sopralluogo, nel preventivo: qui si legge soltanto.
    var isFromSurvey = false
}

struct SiteAdvice: Identifiable, Hashable, Sendable {
    enum Priority: Int, Sendable { case high, medium, low }
    let title: String
    let body: String
    let priority: Priority
    var id: String { title }
}

struct SiteWeather: Identifiable, Hashable, Sendable {
    let day: Int
    let high: Int
    /// Millimetri di pioggia previsti.
    let rain: Double
    var id: Int { day }
}

struct SitePhoto: Identifiable, Hashable, Sendable {
    let id: String
    var caption: String?
    var phaseID: String?
    let author: String
    let date: Date
    /// Le foto aggiunte per prova; quelle finte non hanno un file.
    var file: URL?
}

struct SiteDocument: Identifiable, Hashable, Sendable {
    let id: String
    var name: String
    let bytes: Int
    let author: String
    let date: Date
    var file: URL?
}

/// Un cantiere. Nasce da solo quando il suo preventivo viene inviato o accettato.
struct SiteRecord: Identifiable, Hashable, Sendable {
    let id: String
    let quoteID: String
    var name: String
    var address: String?
    var latitude: Double?
    var longitude: Double?
    var start: Int?
    var plannedEnd: Int?
    var dailyCost: Double?
    /// Il costo al giorno l'ha proposto l'IA e nessuno l'ha cambiato.
    var isDailyCostSuggested = false
    var penaltyPerDay: Double?
    var marginPercent: Double = 20
    var vatRate: Double = 10
    var completedOn: Int?
    /// Fasi e SAL sono già stati ricavati dal preventivo accettato.
    var isPrepared = false
    var phases: [SitePhase] = []
    var milestones: [SiteMilestone] = []
    var events: [SiteEvent] = []
    var notes: [SiteNote] = []
    var advice: [SiteAdvice] = []
    var weather: [SiteWeather] = []
    var photos: [SitePhoto] = []
    var documents: [SiteDocument] = []
    /// Quello che sa solo il server; `nil` nella dimostrazione.
    var remote: Remote?

    struct Remote: Hashable, Sendable {
        /// Nell'elenco arrivano solo i numeri: fasi, SAL e il resto si caricano aprendo il cantiere.
        var isLoaded: Bool
        var isPending: Bool
        var isWithdrawn: Bool
        var archivedOn: Int?
        var quotes: [QuoteSummary]
        /// I numeri del server; `nil` dopo una modifica, finché non risponde: intanto si calcolano qui.
        var metrics: SiteMetrics?
        var logistics: Int?
    }

    /// Avanzamento pesato sull'importo delle fasi (a numero di fasi se senza importi).
    var progress: Double {
        guard !phases.isEmpty else { return 0 }
        let total = phases.reduce(0) { $0 + max(0, $1.weight) }
        guard total > 0 else { return Double(phases.filter { $0.doneOn != nil }.count) / Double(phases.count) * 100 }
        return phases.filter { $0.doneOn != nil }.reduce(0) { $0 + max(0, $1.weight) } / total * 100
    }

    var workdays: Int { phases.reduce(0) { $0 + ($1.days ?? 0) } }

    /// La fine che risulta mettendo in fila le fasi da quel giorno.
    func suggestedEnd(from start: Int?) -> Int? {
        guard let start, workdays > 0 else { return nil }
        return Day.addWorkdays(Day.nextWorkday(start), workdays - 1)
    }

    /// Rimette in fila le date delle fasi e fa scattare i SAL automatici.
    mutating func settle(today: Int = Day.today) {
        var next = start.map(Day.nextWorkday)
        for index in phases.indices {
            guard let day = next, let days = phases[index].days else {
                phases[index].start = nil
                phases[index].end = nil
                continue
            }
            phases[index].start = day
            phases[index].end = Day.addWorkdays(day, days - 1)
            next = Day.nextWorkday(phases[index].end! + 1)
        }
        let isDone = progress >= 99.99
        for index in milestones.indices where milestones[index].invoicedOn == nil {
            switch milestones[index].trigger {
            case .phase(let id): milestones[index].reachedOn = phases.first { $0.id == id }?.doneOn
            case .start: milestones[index].reachedOn = start.flatMap { $0 <= today ? $0 : nil }
            case .end: milestones[index].reachedOn = isDone ? milestones[index].reachedOn ?? today : nil
            case .accept, .manual: break
            }
        }
    }
}

// MARK: - Calcoli

struct SiteMetrics: Hashable, Sendable {
    var contractNet = 0.0
    var contractGross = 0.0
    var progress = 0.0
    var milestonesTotal = 0.0
    var invoiced = 0.0
    var paid = 0.0
    /// SAL raggiunti e non ancora fatturati: soldi fermi.
    var toInvoice = 0.0
    var expected: Double?
    var forecastEnd: Int?
    var delayDays = 0
    var dailyBurn = 0.0
    var margin = 0.0
    var health = SiteHealth.pending

    var toCollect: Double { max(0, invoiced - paid) }
    var delayCost: Double { Double(delayDays) * dailyBurn }
    /// Giorni di ritardo oltre i quali il cantiere va in perdita.
    var breakEvenDays: Int? { dailyBurn > 0 ? Int(margin / dailyBurn) : nil }
}

/// Un cantiere con i suoi preventivi, il cliente e i numeri già calcolati.
struct SiteEntry: Identifiable, Hashable {
    enum Archive: Hashable { case completed(Int), withdrawn }

    let record: SiteRecord
    /// Il principale e poi i lavori extra inviati o accettati.
    let quotes: [QuoteSummary]
    let client: ClientRecord?
    let archive: Archive?
    let isPending: Bool
    let metrics: SiteMetrics

    var id: String { record.id }
    var isActive: Bool { archive == nil && !isPending }
    var clientName: String { quotes.first?.clientName ?? "Nessun cliente" }

    init(_ record: SiteRecord, quotes: [QuoteSummary], client: ClientRecord?, today: Int) {
        self.record = record
        self.quotes = quotes
        self.client = client
        let status = quotes.first?.status
        if let remote = record.remote {
            archive = record.completedOn.map(Archive.completed) ?? (remote.isWithdrawn ? .withdrawn : nil)
            isPending = archive == nil && remote.isPending
        } else {
            archive = record.completedOn.map(Archive.completed)
                ?? (status == .accepted || status == .sent ? nil : .withdrawn)
            isPending = archive == nil && status == .sent
        }
        metrics = record.remote?.metrics ?? Self.compute(record, quotes, isPending: isPending, today: today)
    }

    /// Imponibile di un SAL: percentuale del suo preventivo o importo fisso.
    func value(of milestone: SiteMilestone) -> Double { Self.value(of: milestone, quotes) }

    private static func value(of milestone: SiteMilestone, _ quotes: [QuoteSummary]) -> Double {
        if let amount = milestone.amount { return amount }
        guard let percent = milestone.percent else { return 0 }
        let quote = quotes.first { $0.id == milestone.quoteID } ?? quotes.first
        return (quote?.total ?? 0) * percent / 100
    }

    private static func compute(_ site: SiteRecord, _ quotes: [QuoteSummary], isPending: Bool, today: Int) -> SiteMetrics {
        var m = SiteMetrics()
        m.contractNet = quotes.filter { $0.status == .accepted }.reduce(0) { $0 + $1.total }
        m.contractGross = m.contractNet * (1 + site.vatRate / 100)
        for milestone in site.milestones {
            let value = value(of: milestone, quotes)
            m.milestonesTotal += value
            if milestone.invoicedOn != nil { m.invoiced += value }
            if milestone.paidOn != nil { m.paid += value }
            if milestone.reachedOn != nil, milestone.invoicedOn == nil { m.toInvoice += value }
        }
        m.progress = site.progress

        // Programma delle fasi: la curva dell'avanzamento atteso nel tempo.
        // Senza fasi con le date vale una retta tra inizio e fine prevista.
        let planned = site.phases.compactMap { phase in
            phase.start.flatMap { start in phase.end.map { (weight: max(0, phase.weight), start: start, end: $0 + 1) } }
        }
        let weights = planned.reduce(0) { $0 + $1.weight }
        let total = weights > 0 ? weights : Double(planned.count)
        func plannedAt(_ day: Int) -> Double {
            guard !planned.isEmpty else {
                guard let start = site.start, let end = site.plannedEnd else { return 0 }
                return min(100, max(0, Double(day - start) / Double(max(1, end - start)) * 100))
            }
            return planned.reduce(0) { sum, phase in
                sum + (weights > 0 ? phase.weight : 1)
                    * min(1, max(0, Double(day - phase.start) / Double(max(1, phase.end - phase.start))))
            } / total * 100
        }

        if let start = site.start {
            if site.plannedEnd != nil || !planned.isEmpty { m.expected = min(100, plannedAt(today)) }
            // Ritardo: il giorno in cui il programma prevedeva l'avanzamento di
            // oggi; la distanza da oggi sono i giorni di ritardo.
            if let end = site.plannedEnd, m.progress < 100, today > start {
                var earned = start
                while earned < today, plannedAt(earned + 1) <= m.progress + 0.01 { earned += 1 }
                m.delayDays = max(0, today - earned - 1)
                if today > end { m.delayDays = max(m.delayDays, today - end) }
            }
            m.forecastEnd = m.progress >= 100 ? today : site.plannedEnd.map { $0 + m.delayDays }
        }
        m.dailyBurn = (site.dailyCost ?? 0) + (site.penaltyPerDay ?? 0)
        m.margin = m.contractNet * site.marginPercent / 100

        m.health = if isPending { .pending }
            else if m.progress >= 100 { .done }
            else if site.start == nil { m.progress > 0 ? .onTrack : .notStarted }
            else if today < site.start! { .notStarted }
            else if m.delayDays >= 5 { .late }
            else if m.delayDays > 0 { .atRisk }
            else { .onTrack }
        return m
    }

    /// Nome, cliente, indirizzo e codici dei preventivi.
    func matches(_ search: String) -> Bool {
        let needle = search.trimmingCharacters(in: .whitespaces)
        if needle.isEmpty { return true }
        return ([record.name, clientName, record.address ?? ""] + quotes.map(\.code))
            .contains { $0.localizedStandardContains(needle) }
    }

    /// Prima ciò che richiede attenzione: ritardo, rischio, soldi da fatturare.
    static func byAttention(_ a: SiteEntry, _ b: SiteEntry) -> Bool {
        if a.metrics.health != b.metrics.health { return a.metrics.health.rawValue < b.metrics.health.rawValue }
        if a.metrics.toInvoice != b.metrics.toInvoice { return a.metrics.toInvoice > b.metrics.toInvoice }
        return a.record.name.localizedStandardCompare(b.record.name) == .orderedAscending
    }

    private var archivedOn: Int { record.completedOn ?? record.remote?.archivedOn ?? quotes.first.map { Day.of($0.updatedAt) } ?? 0 }
    static func byArchiveDate(_ a: SiteEntry, _ b: SiteEntry) -> Bool { a.archivedOn > b.archivedOn }
}

// MARK: - Nel magazzino dei dati

extension DataStore {
    nonisolated static func siteID(for quoteID: String) -> String { "site-\(quoteID)" }

    /// Il cantiere di un preventivo, se c'è.
    func siteID(of quoteID: String) -> String? { sites.first { $0.quoteID == quoteID }?.id }

    var siteEntries: [SiteEntry] {
        let today = Day.today
        return sites.map { entry($0, today: today) }
    }

    func siteEntry(_ id: String) -> SiteEntry? {
        sites.first { $0.id == id }.map { entry($0, today: Day.today) }
    }

    private func entry(_ site: SiteRecord, today: Int) -> SiteEntry {
        if let remote = site.remote {
            // Quello che si sa dall'elenco è più completo; un preventivo nel cestino c'è solo qui.
            let own = remote.quotes.map { chip in quotes.first { $0.id == chip.id } ?? chip }
            let owner = own.first
            return SiteEntry(site, quotes: own, client: clients.first { $0.id == owner?.clientID } ?? clients.first { $0.name == owner?.clientName }, today: today)
        }
        let main = quotes.first { $0.id == site.quoteID }
        let extras = quotes.filter { $0.parentID == site.quoteID && ($0.status == .accepted || $0.status == .sent) }
            .sorted { $0.code < $1.code }
        return SiteEntry(site, quotes: (main.map { [$0] } ?? []) + extras,
                         client: clients.first { $0.id == main?.clientID }, today: today)
    }

    /// Ogni modifica passa da qui: poi date delle fasi e SAL si riallineano da soli.
    func updateSite(_ id: String, _ change: (inout SiteRecord) -> Void) {
        guard let index = sites.firstIndex(where: { $0.id == id }) else { return }
        let old = sites[index]
        var site = old
        change(&site)
        guard site != old, allowsWriting() else { return }
        if isLive { syncSite(from: old, to: site) }
        site.settle()
        site.remote?.metrics = nil
        sites[index] = site
    }

    /// I cantieri nascono da soli quando un preventivo è inviato o accettato;
    /// fasi e SAL arrivano con l'accettazione (nell'app vera li ricava l'IA).
    func createMissingSites() {
        for quote in quotes where !quote.isExtra && (quote.status == .sent || quote.status == .accepted) {
            if !sites.contains(where: { $0.quoteID == quote.id }) {
                // L'indirizzo è quello scritto nel preventivo; se manca, quello del cliente.
                let address = openedEditor(for: quote.id)?.quote.siteAddress.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                sites.append(SampleSites.new(for: quote, address: address.isEmpty ? clients.first { $0.id == quote.clientID }?.address : address))
            }
            if quote.status == .accepted, let index = sites.firstIndex(where: { $0.quoteID == quote.id }), !sites[index].isPrepared {
                SampleSites.prepare(&sites[index], total: quote.total)
            }
        }
    }
}
