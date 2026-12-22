import SwiftUI

/// I dati, uno per tutta l'app: ogni finestra o scheda del Mac li vede uguali
/// (cambi un preventivo in una scheda, l'altra si aggiorna). Arrivano dal server
/// (`Data/Server/LiveStore.swift`) o, nella dimostrazione, sono inventati.
@Observable
@MainActor
final class DataStore {
    static let shared = DataStore()

    /// I dati sono quelli del server: le modifiche si mandano lì.
    @ObservationIgnored private(set) var isLive = false

    var quotes: [QuoteSummary] = [] { didSet { if !isLive { createMissingSites() } } }
    var sites: [SiteRecord] = []
    var clients: [ClientRecord] = []
    var recentIDs: [String] = [] { didSet { saveRecents() } }
    var company = CompanySettings()
    /// L'ultimo numero dato, anno per anno (`quote_year_counters`).
    var counters: [Int: Int] = [:]
    var trash: [TrashedQuote] = []
    /// Il contenuto dei preventivi nel cestino già aperti: ripristinati, tornano com'erano.
    @ObservationIgnored private var trashedContents: [String: EditorQuote] = [:]
    var letters: [LetterRecord] = []
    var users: [UserRecord] = []
    var sessions: [SessionRecord] = []
    var audit: [AuditRecord] = []
    /// Le notifiche di tutti, dalla più recente: ognuno vede le sue (`myNotifications`).
    var notifications: [NotificationRecord] = [] { didSet { showBadgeInDock() } }
    var myUserID = ""
    var mySessionID = ""
    /// «Visualizza come»: l'utente con i cui occhi si guarda l'app.
    var viewedUserID: String? { didSet { showBadgeInDock() } }
    /// Il riassunto del giorno dell'assistente.
    var briefing: Briefing?

    /// Gli editor aperti almeno una volta. Uno per preventivo e per tutta l'app:
    /// lo stesso preventivo in due schede è sempre lo stesso contenuto.
    @ObservationIgnored private(set) var editors: [String: QuoteEditorModel] = [:]
    /// Cresce quando si carica un preventivo: chi lo aspettava si ridisegna.
    private var loadedEditors = 0

    // Vedi LiveStore.swift.
    @ObservationIgnored var lastWrite: Task<Void, Never>?
    @ObservationIgnored var pendingWrites = 0
    /// Quante modifiche sono partite finora: una lettura cominciata prima di una modifica è già vecchia.
    @ObservationIgnored var writes = 0
    @ObservationIgnored var needsReload = false
    @ObservationIgnored var lastLoad = Date.distantPast
    /// Di quando sono i dati che si vedono.
    var dataDate: Date?
    /// Qualcosa è cambiato dall'ultima lettura completa.
    @ObservationIgnored var hasNews = false
    /// Cambia a ogni accesso: le risposte in ritardo di prima si buttano.
    @ObservationIgnored private(set) var visit = 0
    /// Id provvisori → id del server, per ciò che si è appena creato.
    @ObservationIgnored var serverIDs: [String: String] = [:]

    private init() {}

    /// Da capo: vuoto se i dati arrivano dal server, altrimenti gli esempi.
    func reset() {
        visit += 1
        let source = Server.shared.source
        isLive = source.isLive
        editors = [:]
        trashedContents = [:]
        serverIDs = [:]
        briefing = nil
        viewedUserID = nil
        lastLoad = .distantPast
        dataDate = nil
        hasNews = false
        needsReload = false
        // La coda di prima si ferma da sola: qui si riparte da zero.
        lastWrite = nil
        pendingWrites = 0
        Connection.shared.reset()
        let isDemo = !isLive
        users = isDemo ? SampleAdmin.users : []
        myUserID = isDemo ? "u1" : ""
        mySessionID = isDemo ? "s1" : ""
        clients = isDemo ? SampleClients.all : []
        sites = isDemo ? SampleSites.all : []
        quotes = isDemo ? SampleData.quotes.map { quote in
            var quote = quote
            quote.clientID = SampleClients.all.first { $0.name == quote.clientName }?.id
            return quote
        } : []
        recentIDs = isDemo ? SampleData.recentIDs : []
        trash = isDemo ? SampleData.trash : []
        letters = isDemo ? SampleLetters.all : []
        sessions = isDemo ? SampleAdmin.sessions : []
        audit = isDemo ? SampleAdmin.audit : []
        notifications = isDemo ? SampleNotifications.all : []
        company = isDemo ? .sample : CompanySettings()
        counters = isDemo ? [2026: 118] : [:]
        if isDemo { briefing = Briefing(message: SampleData.briefing) }
    }

    // MARK: Editor

    /// L'editor di un preventivo; `nil` finché il server non l'ha mandato (`openEditor`).
    func editor(for id: String) -> QuoteEditorModel? {
        _ = loadedEditors
        if let editor = editors[id] { return editor }
        guard !isLive, let summary = quotes.first(where: { $0.id == id }) else { return nil }
        let editor = QuoteEditorModel(SampleQuotes.detail(for: summary), store: self)
        editors[id] = editor
        return editor
    }

    func adopt(_ quote: EditorQuote) { editors[quote.id] = QuoteEditorModel(quote, store: self) }

    /// Un preventivo appena arrivato dal server.
    func adopt(_ detail: Wire.Detail) {
        editors[detail.id] = QuoteEditorModel(detail.quote, store: self, sync: QuoteSync(detail))
        loadedEditors += 1
    }

    /// Dalla copia su questo Mac, con le modifiche che aspettano di partire.
    func adopt(_ kept: Shelf.Kept) {
        editors[kept.saved.id] = QuoteEditorModel(kept.draft ?? kept.saved, store: self, sync: QuoteSync(kept))
        loadedEditors += 1
    }

    /// Solo se l'editor esiste già: le azioni dell'elenco non ne creano.
    func openedEditor(for id: String) -> QuoteEditorModel? { editors[id] }

    func keepContents(_ ids: Set<String>) {
        for id in ids {
            if !isLive { trashedContents[id] = editors[id]?.quote }
            editors[id] = nil
        }
    }

    func restoreContents(_ ids: Set<String>) {
        for id in ids {
            guard var content = trashedContents.removeValue(forKey: id) else { continue }
            content.status = .draft
            adopt(content)
        }
    }

    func dropContents(_ ids: Set<String>) { ids.forEach { trashedContents[$0] = nil } }

    /// Le modifiche dell'editor arrivano nell'elenco, nei recenti e nella Home.
    func updateSummary(from detail: EditorQuote) {
        guard let index = quotes.firstIndex(where: { $0.id == detail.id }) else { return }
        var summary = quotes[index]
        summary.title = detail.title
        summary.status = detail.status
        summary.clientID = detail.clientID
        summary.clientName = detail.clientName
        // Al centesimo: i conti del server arrotondano in un altro punto.
        if abs(summary.total - detail.totals.taxable) >= 0.01 { summary.total = detail.totals.taxable }
        summary.publicLinkActive = detail.publicLinkActive
        guard summary != quotes[index] else { return }
        summary.updatedAt = .now
        quotes[index] = summary
    }
}

/// Il saluto dell'assistente nella Home.
struct Briefing: Hashable {
    var message: String
    var tips: [String] = []
}
