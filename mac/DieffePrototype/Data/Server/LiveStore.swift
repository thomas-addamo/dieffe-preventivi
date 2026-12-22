import SwiftUI

// Il magazzino collegato al server: caricare, aggiornare, mandare le modifiche.
//
// Una modifica si vede subito e poi parte, una alla volta e nell'ordine in cui è
// stata fatta. Se il server la rifiuta si avvisa e si rilegge tutto: quello che si
// vede torna a essere quello che c'è davvero.

extension DataStore {
    private var server: Server { .shared }

    // MARK: Leggere

    /// All'accesso: finché non c'è tutto, l'app mostra il logo.
    func loadEverything() async throws {
        let visit = visit
        async let home = server.get("/api/app/home", as: Wire.Home.self)
        async let clients = server.get("/api/app/clients", as: [Wire.Client].self)
        async let settings = server.get("/api/settings", as: Wire.Settings?.self)
        // Senza questi l'app si apre lo stesso.
        async let prices = try? server.get("/api/price-list", as: [Wire.Price].self)
        async let tidying = try? server.get("/api/price-list/maintenance", as: Wire.Tidying.self)
        async let sites = try? server.get("/api/sites", as: Wire.SiteList.self)
        async let archive = try? server.get("/api/sites/archive", as: Wire.SiteList.self)
        async let trash = try? server.get("/api/quotes/trash", as: [Wire.Trashed].self)
        async let notices = try? server.get("/api/notifications?limit=30", as: Wire.Notices.self)
        async let letters = try? loadedLetters()

        let main = try await (home, clients, settings)
        let rest = await (prices, tidying, sites, archive, trash, notices, letters)
        let isAdmin = main.0.user.role == UserRole.admin.rawValue
        async let users = isAdmin ? try? server.get("/api/users", as: [Wire.User].self) : nil
        async let sessions = isAdmin ? try? server.get("/api/admin/sessions", as: Wire.Sessions.self) : nil
        async let audit = isAdmin ? try? server.get("/api/admin/audit-log", as: [Wire.Event].self) : nil
        let admin = await (users, sessions, audit)
        guard visit == self.visit else { throw CancellationError() }

        let user = main.0.user
        if viewedUserID == nil { myUserID = user.id }
        var people = admin.0?.map(\.record) ?? self.users
        let me = UserRecord(id: user.id, name: user.name, email: user.email ?? "", role: UserRole(rawValue: user.role) ?? .viewer)
        if !people.contains(where: { $0.id == user.id }) { people.append(me) }
        self.users = people
        if let list = admin.1 {
            mySessionID = list.currentId
            self.sessions = list.sessions.map(\.record)
        }
        if let list = admin.2 { self.audit = list.map(\.record) }

        self.clients = main.1.map(\.record)
        if let settings = main.2 { setCompany(settings.company) }
        setQuotes(main.0.quotes.map(\.summary))
        if let list = rest.0 { self.prices = list.map(\.item) }
        if let state = rest.1 { setTidying(state) }
        setSites(rest.2, archive: rest.3)
        if let list = rest.4 { self.trash = list.map(\.record).sorted(by: TrashedQuote.areInOrder) }
        if let list = rest.5 { notifications = list.notifications.map(\.record) }
        if let list = rest.6 { self.letters = list }
        countUsedCodes()
        let isFirst = lastLoad == .distantPast
        lastLoad = .now
        if isFirst { recentIDs = savedRecents() }
        Task { await loadBriefing() }
    }

    /// Rilegge tutto senza disturbare: niente se ci sono modifiche in partenza.
    func refresh(force: Bool = false) async {
        guard isLive, pendingWrites == 0, force || Date.now.timeIntervalSince(lastLoad) > 60 else { return }
        lastLoad = .now
        let open = Array(editors.values)
        do { try await loadEverything() } catch {
            if force, !(error is CancellationError), error as? ServerError != .unauthorized { Account.shared.notice = error.localizedDescription }
        }
        for editor in open { await editor.refresh() }
        for site in sites where loadedSites.contains(site.id) { await loadSite(site.id) }
    }

    private var loadedSites: Set<String> { Set(sites.filter { $0.remote?.isLoaded == true }.map(\.id)) }

    private func setQuotes(_ list: [QuoteSummary]) {
        // Chi ha un preventivo aperto con modifiche non ancora salvate vede le sue.
        quotes = list
        for editor in editors.values where editor.hasUnsavedChanges { updateSummary(from: editor.quote) }
    }

    /// I preventivi e il cestino, dopo un'azione che ne cambia tanti.
    func reloadQuotes() async throws {
        let visit = visit
        async let home = server.get("/api/app/home", as: Wire.Home.self)
        async let trash = try? server.get("/api/quotes/trash", as: [Wire.Trashed].self)
        let result = try await (home, trash)
        guard visit == self.visit else { return }
        setQuotes(result.0.quotes.map(\.summary))
        if let list = result.1 { self.trash = list.map(\.record).sorted(by: TrashedQuote.areInOrder) }
        countUsedCodes()
    }

    func loadBriefing() async {
        struct Reply: Decodable, Sendable {
            struct AI: Decodable, Sendable { let message: String?, tips: [String]? }
            let ai: AI?
        }
        guard isLive else { return }
        let visit = visit, hour = Calendar.current.component(.hour, from: .now)
        guard let reply = try? await server.get("/api/ai/briefing?hour=\(hour)&ai=1", as: Reply.self), visit == self.visit else { return }
        briefing = reply.ai?.message?.trimmed.map { Briefing(message: $0, tips: reply.ai?.tips ?? []) }
    }

    func loadNotifications() async {
        guard isLive, pendingWrites == 0 else { return }
        let visit = visit
        guard let list = try? await server.get("/api/notifications?limit=30", as: Wire.Notices.self), visit == self.visit, pendingWrites == 0 else { return }
        let new = list.notifications.map(\.record)
        if new != notifications { notifications = new }
    }

    func setCompany(_ new: CompanySettings) {
        var new = new
        if new.logoURL == company.logoURL { new.logo = company.logo }
        company = new
        guard new.logo == nil, let url = new.logoURL else { return }
        Task {
            guard let (data, _) = try? await URLSession.shared.data(from: url), company.logoURL == url else { return }
            company.logo = data
        }
    }

    // MARK: Listino

    func setTidying(_ state: Wire.Tidying) {
        priceRetention = state.retentionMonths
        priceReport = state.report?.report
    }

    func reloadPrices() async throws {
        let list = try await server.get("/api/price-list", as: [Wire.Price].self)
        prices = list.map(\.item)
    }

    // MARK: Cantieri

    private func setSites(_ active: Wire.SiteList?, archive: Wire.SiteList?) {
        guard active != nil || archive != nil else { return }
        let kept = Dictionary(uniqueKeysWithValues: sites.map { ($0.id, $0) })
        let lists = [active, archive].compactMap(\.self)
        sites = lists.flatMap { list in list.sites.map { $0.record(list.upcoming ?? []) } }.map { new in
            // Di un cantiere già aperto si tengono i dettagli finché non arrivano quelli nuovi.
            guard var old = kept[new.id], old.remote?.isLoaded == true, var remote = new.remote else { return new }
            remote.isLoaded = true
            remote.logistics = old.remote?.logistics
            old.name = new.name
            old.completedOn = new.completedOn
            old.remote = remote
            return old
        }
    }

    func reloadSites() async {
        guard isLive else { return }
        let visit = visit
        async let active = try? server.get("/api/sites", as: Wire.SiteList.self)
        async let archive = try? server.get("/api/sites/archive", as: Wire.SiteList.self)
        let lists = await (active, archive)
        guard visit == self.visit else { return }
        setSites(lists.0, archive: lists.1)
    }

    @discardableResult
    func loadSite(_ id: String) async -> Bool {
        guard isLive else { return true }
        let visit = visit
        do {
            let detail = try await server.get("/api/sites/\(id)", as: Wire.SiteDetail.self)
            guard visit == self.visit, pendingWrites == 0, let index = sites.firstIndex(where: { $0.id == id }) else { return true }
            let record = detail.record
            if sites[index] != record { withAnimation(Motion.smooth) { sites[index] = record } }
            return true
        } catch { return false }
    }

    // MARK: Editor

    /// Carica un preventivo per aprirlo.
    func openEditor(_ id: String) async throws {
        guard isLive, editors[id] == nil else { return }
        let visit = visit
        let detail = try await server.get("/api/quotes/\(id)", as: Wire.Detail.self)
        guard visit == self.visit, editors[id] == nil else { return }
        adopt(detail)
    }

    // MARK: Scrivere

    /// Con i dati veri, per ora, si guarda e basta; e chi è «Visualizzatore» non modifica.
    var isReadOnly: Bool {
        isLive && (server.source.isReadOnly || (user(viewedUserID) ?? me).role == .viewer)
    }

    /// Da chiedere prima di cambiare qualcosa: se non si può, lo spiega.
    func allowsWriting() -> Bool {
        guard isReadOnly else { return true }
        Account.shared.notice = server.source.isReadOnly ? ServerError.readOnly.localizedDescription : "Con il ruolo di Visualizzatore si può solo guardare."
        return false
    }

    /// Manda al server una modifica già mostrata.
    func send(_ work: @escaping @MainActor () async throws -> Void) {
        guard isLive else { return }
        let before = lastWrite, visit = visit
        pendingWrites += 1
        lastWrite = Task {
            await before?.value
            if visit == self.visit {
                do { try await work() } catch ServerError.unauthorized {} catch {
                    Account.shared.notice = error.localizedDescription
                    needsReload = true
                }
            }
            pendingWrites -= 1
            guard pendingWrites == 0, needsReload, visit == self.visit else { return }
            needsReload = false
            await refresh(force: true)
        }
    }

    /// Aspetta che sia tutto salvato: prima di uscire, cambiare utente o chiudere l'app.
    func finishWriting() async {
        await lastWrite?.value
        for editor in editors.values { try? await editor.flush() }
        await lastWrite?.value
    }

    var hasUnsavedWork: Bool { isLive && (pendingWrites > 0 || editors.values.contains(where: \.hasUnsavedChanges)) }

    /// L'id del server per qualcosa che forse è appena stato creato.
    func serverID(_ id: String) -> String { serverIDs[id] ?? id }

    // MARK: Recenti

    private var recentsKey: String { "recents.\(server.source.rawValue).\(viewedUserID ?? myUserID)" }

    func saveRecents() {
        guard isLive, lastLoad != .distantPast else { return }
        UserDefaults.standard.set(recentIDs, forKey: recentsKey)
    }

    private func savedRecents() -> [String] {
        let known = Set(quotes.map(\.id))
        return (UserDefaults.standard.stringArray(forKey: recentsKey) ?? []).filter(known.contains)
    }

    /// Il contatore dei codici sta sul server: qui si ricava dai codici già dati.
    private func countUsedCodes() {
        let year = Calendar.current.component(.year, from: .now)
        let numbers = (quotes + trash.map(\.quote)).compactMap { quote -> Int? in
            let parts = quote.code.split(separator: "-")
            guard parts.count == 3, parts[1] == "\(year)" else { return nil }
            return Int(parts[2])
        }
        counters[year] = numbers.max() ?? 0
    }
}
