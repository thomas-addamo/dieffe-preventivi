import SwiftUI

/// Le sezioni della barra laterale (PROGETTO.md §3.1), nell'ordine in cui compaiono.
enum AppSection: String, CaseIterable, Identifiable, Hashable {
    case home, preventivi, extra, clienti, cantieri
    case listino, comunicazioni, statistiche
    case utenti, sessioni, audit, notifica
    case cestino

    var id: String { rawValue }

    enum Group: String, CaseIterable {
        case lavoro = "Lavoro"
        case strumenti = "Strumenti"
        case admin = "Amministrazione"
    }

    var group: Group {
        switch self {
        case .home, .preventivi, .extra, .clienti, .cantieri: .lavoro
        case .listino, .comunicazioni, .statistiche, .cestino: .strumenti
        case .utenti, .sessioni, .audit, .notifica: .admin
        }
    }

    var title: String {
        switch self {
        case .home: "Home"
        case .preventivi: "Preventivi"
        case .extra: "Lavori extra"
        case .clienti: "Clienti"
        case .cantieri: "Cantieri"
        case .listino: "Listino"
        case .comunicazioni: "Comunicazioni"
        case .statistiche: "Statistiche"
        case .utenti: "Utenti"
        case .sessioni: "Sessioni attive"
        case .audit: "Audit log"
        case .notifica: "Invia notifica"
        case .cestino: "Cestino"
        }
    }

    /// L'indirizzo della pagina sul sito, usato dai collegamenti delle notifiche.
    var path: String {
        switch self {
        case .home: "dashboard"
        case .extra: "lavori-extra"
        default: rawValue
        }
    }

    /// SF Symbols scelti per avere lo stesso peso visivo (niente simboli con
    /// assi, badge o dettagli fitti). La barra laterale usa la versione piena
    /// (`.fill`) solo sulla voce selezionata.
    var symbol: String {
        switch self {
        case .home: "house"
        case .preventivi: "doc.text"
        case .extra: "doc.badge.plus"
        case .clienti: "person.2"
        case .cantieri: "hammer"
        case .listino: "list.bullet.rectangle"
        case .comunicazioni: "envelope"
        case .statistiche: "chart.bar"
        case .cestino: "trash"
        case .utenti: "person.crop.circle"
        case .sessioni: "laptopcomputer.and.iphone"
        case .audit: "list.bullet.clipboard"
        case .notifica: "bell"
        }
    }

    /// ⌘1…⌘8, come nel menu dell'app Electron di oggi.
    var shortcut: KeyEquivalent? {
        switch self {
        case .home: "1"
        case .preventivi: "2"
        case .extra: "3"
        case .clienti: "4"
        case .cantieri: "5"
        case .listino: "6"
        case .comunicazioni: "7"
        case .statistiche: "8"
        case .cestino: nil
        default: nil
        }
    }
}

/// Una voce selezionabile della barra laterale: una sezione o un preventivo
/// aperto di recente. Un solo tipo di selezione = frecce della tastiera,
/// evidenziazione e VoiceOver uguali per tutte le righe.
enum SidebarItem: Hashable {
    case section(AppSection)
    case quote(String)
    case site(String)

    var section: AppSection {
        switch self {
        case .section(let section): section
        case .quote: .preventivi
        case .site: .cantieri
        }
    }
}

/// Gli elenchi che possono prendere il posto del menu nella barra laterale.
enum SideList: String {
    case quotes, sites

    init?(_ section: AppSection) {
        switch section {
        case .preventivi: self = .quotes
        case .cantieri: self = .sites
        default: return nil
        }
    }

    var label: String { self == .quotes ? "Elenco preventivi" : "Elenco cantieri" }
    var shortcut: String { self == .quotes ? "⇧⌘2" : "⇧⌘5" }
}

/// I dati del prototipo, uno per tutta l'app: ogni finestra o scheda del Mac li
/// vede uguali (cambi un preventivo in una scheda, l'altra si aggiorna).
@Observable
@MainActor
final class DataStore {
    static let shared = DataStore()

    var quotes: [QuoteSummary] = SampleData.quotes {
        didSet { createMissingSites() }
    }
    var sites: [SiteRecord] = SampleSites.all
    var clients: [ClientRecord] = SampleClients.all
    var recentIDs: [String] = SampleData.recentIDs
    var company = CompanySettings()
    /// L'ultimo numero dato, anno per anno (`quote_year_counters`).
    var counters = [2026: 118]
    var trash: [TrashedQuote] = SampleData.trash
    /// Il contenuto dei preventivi nel cestino già aperti: ripristinati, tornano com'erano.
    @ObservationIgnored private var trashedContents: [String: EditorQuote] = [:]
    var letters: [LetterRecord] = SampleLetters.all
    var users: [UserRecord] = SampleAdmin.users
    var sessions: [SessionRecord] = SampleAdmin.sessions
    var audit: [AuditRecord] = SampleAdmin.audit
    /// Le notifiche di tutti, dalla più recente: ognuno vede le sue (`myNotifications`).
    var notifications: [NotificationRecord] = SampleNotifications.all { didSet { showBadgeInDock() } }
    /// «Visualizza come»: l'utente con i cui occhi si guarda l'app.
    var viewedUserID: String? { didSet { showBadgeInDock() } }
    /// Il listino, sempre nell'ordine del catalogo (`setPrices`).
    var prices: [PriceItem] = SamplePrices.all
    /// Voci salvate nel listino da un preventivo: id della voce → id nel listino.
    var savedPrices: [String: String] = [:]
    /// Dopo quanti mesi senza uso il riordino elimina una voce.
    var priceRetention = 12
    var priceReport: TidyReport? = SamplePrices.report
    /// Gli editor aperti almeno una volta. Uno per preventivo e per tutta l'app:
    /// lo stesso preventivo in due schede è sempre lo stesso contenuto.
    @ObservationIgnored private var editors: [String: QuoteEditorModel] = [:]

    func editor(for id: String) -> QuoteEditorModel? {
        if let editor = editors[id] { return editor }
        guard let summary = quotes.first(where: { $0.id == id }) else { return nil }
        let editor = QuoteEditorModel(SampleQuotes.detail(for: summary), store: self)
        editors[id] = editor
        return editor
    }

    func adopt(_ quote: EditorQuote) { editors[quote.id] = QuoteEditorModel(quote, store: self) }

    /// Solo se l'editor esiste già: le azioni dell'elenco non ne creano.
    func openedEditor(for id: String) -> QuoteEditorModel? { editors[id] }

    func keepContents(_ ids: Set<String>) {
        for id in ids {
            trashedContents[id] = editors[id]?.quote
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
        summary.clientName = detail.clientName
        summary.total = detail.totals.taxable
        summary.publicLinkActive = detail.publicLinkActive
        guard summary != quotes[index] else { return }
        summary.updatedAt = .now
        quotes[index] = summary
    }
}

/// Stato di una finestra (o scheda) dell'app: cosa è selezionato, cosa è aperto.
/// I dati stanno in `DataStore`, condiviso.
@Observable
@MainActor
final class AppModel {
    let store: DataStore
    var selection: SidebarItem? = .section(.home)
    var quotes: [QuoteSummary] {
        get { store.quotes }
        set { store.quotes = newValue }
    }
    var searchText = ""
    /// Nuovo preventivo, importazione o copia.
    var quoteSheet: QuoteSheet?
    /// Il preventivo appena creato: l'editor mette il cursore nella prima sezione.
    var startsWritingQuote: String?
    var showNewExtra = false
    /// Il foglio del cliente: la sua scheda, la modifica o uno nuovo.
    var clientSheet: ClientSheetRequest?
    /// Il cliente appena creato: l'elenco lo evidenzia e lo porta sullo schermo.
    var createdClient: String?
    /// Un messaggio breve che l'editor mostra appena si apre.
    var editorMessage: String?
    var showNotifications = false
    /// L'elenco (preventivi o cantieri) al posto del menu nella barra laterale.
    var sideList: SideList?
    /// La linguetta della pagina del cantiere.
    var siteTab: SiteTab = .progress
    /// Un messaggio breve che la pagina Cantieri mostra appena si apre.
    var sitesMessage: String?
    /// Il foglio del listino: una voce, l'importazione o l'ultimo riordino.
    var priceSheet: PriceSheet?
    /// La voce appena salvata: l'elenco la evidenzia e la porta sullo schermo.
    var savedPrice: String?
    /// Un messaggio breve della pagina Listino.
    var priceMessage: String?
    /// Le categorie chiuse nel catalogo.
    var collapsedPrices: Set<String> = []
    var priceQuestion = ""
    var priceSearch: PriceSearch?
    var isAskingPrices = false
    /// Chiesto dal menu Strumenti: ci pensa la pagina Listino appena c'è.
    var priceTask: PriceTask?
    var statsPeriod = StatsPeriod.year
    /// Le comunicazioni: la lettera sul tavolo e il foglio dell'archivio.
    let letters: LetterDesk
    /// Cresce ogni volta che si lascia questa scheda del Mac per un'altra.
    var tabExits = 0
    /// La notifica che si sta scrivendo, e quella appena arrivata.
    var notice = NoticeDraft()
    var incomingNotice: NoticeDraft?
    var showNewUser = false
    /// Chi sta usando l'app: io, o l'utente di «Visualizza come».
    var currentUser: UserRecord { store.user(store.viewedUserID) ?? store.me }
    var isAdmin: Bool { currentUser.role == .admin }
    var userName: String { currentUser.name }
    var userRole: String { currentUser.role.label }

    /// `id` è un preventivo o un cantiere da aprire in una scheda sua.
    init(store: DataStore = .shared, open id: String? = nil) {
        self.store = store
        letters = LetterDesk(store: store)
        if let id {
            selection = store.sites.contains { $0.id == id } ? .site(id) : .quote(id)
            return
        }
        // Per gli screenshot: -DieffeSection preventivi · -DieffeQuote q1 · -DieffeSite q11 ·
        // -DieffeSiteTab sal · -DieffeSideList quotes|sites
        sideList = UserDefaults.standard.string(forKey: "DieffeSideList").flatMap(SideList.init(rawValue:))
        if let id = UserDefaults.standard.string(forKey: "DieffeSite").map(DataStore.siteID(for:)),
           store.sites.contains(where: { $0.id == id }) {
            selection = .site(id)
            siteTab = UserDefaults.standard.string(forKey: "DieffeSiteTab").flatMap(SiteTab.init(rawValue:)) ?? .progress
        }
        if let raw = UserDefaults.standard.string(forKey: "DieffeSection"), let section = AppSection(rawValue: raw) {
            selection = .section(section)
        }
        if let id = UserDefaults.standard.string(forKey: "DieffeQuote"), store.quotes.contains(where: { $0.id == id }) {
            selection = .quote(id)
        }
    }

    var recentIDs: [String] {
        get { store.recentIDs }
        set { store.recentIDs = newValue }
    }

    // MARK: Azioni sui preventivi (nel prototipo cambiano solo i dati finti)

    func setStatus(_ status: QuoteStatus, for ids: Set<String>) {
        for index in quotes.indices where ids.contains(quotes[index].id) {
            quotes[index].status = status
            quotes[index].updatedAt = .now
            store.openedEditor(for: quotes[index].id)?.statusChangedOutside(status)
        }
    }

    /// Copia come bozza, con il codice successivo; torna l'id della copia. Con un
    /// cliente diverso cambiano anche nome e indirizzo del cantiere.
    @discardableResult
    func duplicate(_ id: String, title: String? = nil, client: (name: String, address: String)? = nil) -> String? {
        guard let original = quote(id), let content = store.editor(for: id)?.quote else { return nil }
        let copy = QuoteSummary(id: "q\(UUID().uuidString.prefix(6))", code: store.takeQuoteCode(),
                                title: title ?? original.title + " (copia)", status: .draft, createdAt: .now, updatedAt: .now,
                                clientName: client?.name ?? original.clientName, authorName: currentUser.firstName, total: original.total)
        if let client { store.ensureClient(client.name, address: client.address) }
        var copied = content.copied(as: copy)
        if let client {
            copied.clientName = client.name
            copied.siteAddress = client.address
        }
        store.adopt(copied)
        quotes.insert(copy, at: 0)
        return copy.id
    }

    /// Nuovo lavoro extra: bozza vuota con lo stesso cliente. Come sul server si
    /// aggancia sempre al preventivo principale e non riusa mai un numero.
    @discardableResult
    func createExtra(of id: String) -> String? {
        guard let start = quote(id) else { return nil }
        let root = start.parentID.flatMap(quote) ?? start
        let last = quotes.filter { $0.parentID == root.id }
            .compactMap { Int($0.code.components(separatedBy: "-E").last ?? "") }.max() ?? 0
        let extra = QuoteSummary(id: "q\(UUID().uuidString.prefix(6))", code: "\(root.code)-E\(last + 1)",
                                 title: "Lavori extra — \(root.title)", status: .draft, createdAt: .now, updatedAt: .now,
                                 clientName: root.clientName, authorName: userName.components(separatedBy: " ").first ?? "",
                                 isExtra: true, parentID: root.id, total: 0)
        quotes.insert(extra, at: 0)
        return extra.id
    }

    /// Crea l'extra e lo apre, pronto da compilare.
    func openNewExtra(of id: String) {
        guard let extra = createExtra(of: id) else { return }
        showNewExtra = false
        editorMessage = "Lavoro extra creato: aggiungi le lavorazioni"
        openQuote(extra)
    }

    /// Dal menu File: dentro un preventivo l'extra è il suo, altrove si sceglie.
    func startNewExtra() {
        if case .quote(let id) = selection { openNewExtra(of: id) } else { showNewExtra = true }
    }

    func showClient(_ id: String) { clientSheet = .init(start: .detail(id)) }

    /// Dal menu File, come oggi: si va in Clienti e si apre il foglio.
    func startNewClient() {
        select(.clienti)
        clientSheet = .init(start: .new)
    }

    /// Dal menu File, come oggi: si va nel Listino e si apre il foglio.
    func startNewPrice() {
        select(.listino)
        priceSheet = .new(category: nil)
    }

    func startPriceTask(_ task: PriceTask) {
        select(.listino)
        searchText = ""
        priceTask = task
    }

    func openSite(_ id: String, tab: SiteTab = .progress) {
        siteTab = tab
        selection = .site(id)
    }

    /// Dal preventivo (o da un suo extra) al cantiere.
    func openSite(ofQuote id: String) {
        openSite(DataStore.siteID(for: quote(id)?.parentID ?? id))
    }

    func extras(of id: String) -> [QuoteSummary] {
        quotes.filter { $0.parentID == id }.sorted { $0.code < $1.code }
    }

    var stats: Stats { Stats(quotes + SampleData.statsHistory, period: statsPeriod) }

    /// Dal menu File, come oggi.
    func startNewLetter() {
        select(.comunicazioni)
        letters.start { $0.reset() }
    }

    var recentQuotes: [QuoteSummary] {
        recentIDs.compactMap { id in quotes.first { $0.id == id } }
    }

    var currentSection: AppSection { selection?.section ?? .home }

    func select(_ section: AppSection) { selection = .section(section) }

    /// Apre un preventivo: va in cima ai recenti (massimo 5), come sull'iPhone.
    func openQuote(_ id: String, inNewTab: Bool = false) {
        recentIDs.removeAll { $0 == id }
        recentIDs.insert(id, at: 0)
        if recentIDs.count > 5 { recentIDs.removeLast(recentIDs.count - 5) }
        if !inNewTab { selection = .quote(id) }
    }

    func removeFromRecents(_ id: String) {
        recentIDs.removeAll { $0 == id }
        if selection == .quote(id) { select(.preventivi) }
    }

    func quote(_ id: String) -> QuoteSummary? { quotes.first { $0.id == id } }

    /// Contatore accanto alla voce della barra laterale (0 = nessun contatore).
    func badge(for section: AppSection) -> Int {
        switch section {
        case .preventivi: quotes.filter { !$0.isExtra && $0.status == .draft }.count
        case .extra: quotes.filter { $0.isExtra && $0.status == .draft }.count
        case .cestino: store.trash.count
        default: 0
        }
    }

    func subtitle(for section: AppSection) -> String {
        switch section {
        case .home:
            // «Lunedì 21 dicembre»: in italiano maiuscola solo la prima lettera.
            let text = Date.now.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(Locale(identifier: "it_IT")))
            return text.prefix(1).uppercased() + text.dropFirst()
        case .preventivi:
            let all = quotes.filter { !$0.isExtra }
            let toSend = all.filter { $0.status == .draft }.count
            return "\(all.count) preventivi · \(toSend) da inviare"
        case .extra:
            let extras = quotes.filter(\.isExtra)
            guard !extras.isEmpty else { return "" }
            return Format.count(extras.count, "lavoro extra", "lavori extra")
                + " su " + Format.count(Set(extras.compactMap(\.parentID)).count, "preventivo", "preventivi")
        case .clienti:
            let linked = store.clientEntries.flatMap(\.quotes)
            let accepted = linked.filter { $0.status == .accepted }.reduce(0) { $0 + $1.total }
            guard !store.clients.isEmpty else { return "" }
            return Format.count(linked.count, "preventivo collegato", "preventivi collegati")
                + " · \(Format.currencyWhole(accepted)) accettati"
        case .listino:
            let active = store.activePrices
            guard !active.isEmpty else { return "" }
            return Format.count(active.count, "voce attiva", "voci attive")
                + " in " + Format.count(Set(active.map(\.category)).count, "categoria", "categorie")
        case .cantieri:
            let sites = store.siteEntries
            guard !sites.isEmpty else { return "" }
            return Format.count(sites.filter(\.isActive).count, "attivo", "attivi")
                + " · \(sites.filter { $0.isPending }.count) in attesa di accettazione"
        case .statistiche:
            return Format.count(stats.total, "preventivo", "preventivi") + " nel periodo selezionato"
        case .utenti: return Format.count(store.activeUsers.count, "persona può entrare", "persone possono entrare")
        case .sessioni: return Format.count(store.sessions.count, "sessione aperta", "sessioni aperte")
        case .audit: return Format.count(store.audit.count, "evento", "eventi")
        case .notifica: return "A tutto il team o a una persona sola"
        case .comunicazioni: return "Lettere su carta intestata, con timbro Dieffe"
        case .cestino:
            guard !store.trash.isEmpty else { return "" }
            return "\(Format.count(store.trash.count, "elemento", "elementi")), recuperabili per 30 giorni"
        }
    }
}
