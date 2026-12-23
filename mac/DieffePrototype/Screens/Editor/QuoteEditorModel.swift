import SwiftUI

/// I campi dell'editor che si modificano sul posto. Un solo elenco = un solo
/// cursore: Tab, Invio, Annulla e il bordo blu guardano tutti qui.
enum EditorField: Hashable {
    case title, address, notes, paymentTerms, discount
    case sectionCode(String), sectionTitle(String), sectionNote(String), lumpSum(String)
    case item(String, ItemField)

    enum ItemField: Hashable { case description, quantity, price, discount }

    /// Il nome nel menu Composizione: «Annulla Prezzo».
    var undoName: String {
        switch self {
        case .title: "Titolo"
        case .address: "Indirizzo del cantiere"
        case .notes: "Note generali"
        case .paymentTerms: "Condizioni di pagamento"
        case .discount: "Sconto generale"
        case .sectionCode: "Codice della sezione"
        case .sectionTitle: "Titolo della sezione"
        case .sectionNote: "Nota della sezione"
        case .lumpSum: "Prezzo a corpo"
        case .item(_, .description): "Descrizione"
        case .item(_, .quantity): "Quantità"
        case .item(_, .price): "Prezzo"
        case .item(_, .discount): "Sconto"
        }
    }

    var itemID: String? {
        if case .item(let id, _) = self { id } else { nil }
    }
}

struct ChatMessage: Identifiable, Equatable {
    let id = UUID()
    let text: String
    let isUser: Bool
}

/// Il preventivo aperto (PROGETTO.md §7.4): contenuto, salvataggio, annulla/ripeti.
///
/// Annulla: mentre si scrive in un campo ⌘Z è quello del campo (lettera per
/// lettera, di sistema); uscendo dal campo tutta la modifica diventa un solo
/// passo con il suo nome. Le azioni (aggiungi, elimina, sposta…) sono un passo l'una.
@Observable
@MainActor
final class QuoteEditorModel {
    enum SaveState: Equatable {
        case saved, saving, failed(String)
        /// Senza connessione: è al sicuro su questo Mac, parte quando torna.
        case kept
    }

    /// Tutto il preventivo. Chi lo legge si ridisegna a ogni lettera: solo la
    /// pagina e il riepilogo; gli altri leggono `head`, `isReadOnly`, `hasSections`.
    private(set) var quote: EditorQuote { didSet { quoteChanged() } }
    /// Il preventivo senza le sezioni: cambia solo quando cambia l'intestazione.
    private(set) var head: EditorQuote
    private(set) var isReadOnly: Bool
    private(set) var hasSections: Bool
    private(set) var saveState: SaveState = .saved

    /// La chiacchierata con l'assistente: resta quando si cambia linguetta.
    var chat: [ChatMessage] = []
    private(set) var isAssistantThinking = false

    @ObservationIgnored private unowned let store: DataStore
    /// Storia di Annulla e Ripristina: è dell'editor, non della finestra, così
    /// ⌘Z vale per i campi, le voci e il pannello allo stesso modo.
    @ObservationIgnored private var undoSteps: [UndoStep] = [] { didSet { historyChanged() } }
    @ObservationIgnored private var redoSteps: [UndoStep] = [] { didSet { historyChanged() } }
    @ObservationIgnored private var editing: (field: EditorField?, before: EditorQuote)? { didSet { historyChanged() } }
    /// Il nome del passo da annullare o ripristinare; `nil` = niente da fare.
    private(set) var undoName: String?
    private(set) var redoName: String?
    @ObservationIgnored private var typingTask: Task<Void, Never>?
    @ObservationIgnored private var saveTask: Task<Void, Never>?
    /// Con i dati del server: cosa c'è già di salvato e come mandare il resto.
    @ObservationIgnored private let sync: QuoteSync?
    @ObservationIgnored private var saving: Task<Void, Error>?
    /// Stato, blocco, link…: finché partono, il salvataggio aspetta.
    @ObservationIgnored private var directRequests = 0

    init(_ quote: EditorQuote, store: DataStore, sync: QuoteSync? = nil) {
        self.quote = quote
        self.store = store
        self.sync = sync
        head = Self.head(quote)
        isReadOnly = quote.lock != nil || store.isReadOnly
        hasSections = !quote.sections.isEmpty
        if hasUnsavedChanges { saveState = .kept }
    }

    private static func head(_ quote: EditorQuote) -> EditorQuote {
        var head = quote
        head.sections = []
        return head
    }

    /// Scrive solo ciò che è cambiato davvero: chi guarda il resto non si ridisegna.
    private func quoteChanged() {
        let head = Self.head(quote)
        if head != self.head { self.head = head }
        let isReadOnly = quote.lock != nil || store.isReadOnly
        if isReadOnly != self.isReadOnly { self.isReadOnly = isReadOnly }
        if hasSections == quote.sections.isEmpty { hasSections.toggle() }
        historyChanged()
    }

    /// Si può ribloccare a mano un blocco automatico tolto prima.
    var canRelock: Bool { quote.lockOverride && (quote.status == .sent || quote.status == .rejected) }

    // MARK: Modifiche

    /// Si cambia una copia e poi la si mette al suo posto: così chi cambia può
    /// anche guardare il preventivo, senza che l'app si chiuda.
    private func apply(_ change: (inout EditorQuote) -> Void) {
        var new = quote
        change(&new)
        quote = new
    }

    /// Un'azione intera: un passo di Annulla.
    func perform(_ name: String, _ change: (inout EditorQuote) -> Void) {
        commitEditing()
        let before = quote
        apply(change)
        guard quote != before else { return }
        registerUndo(name, before: before)
        scheduleSave()
    }

    /// Mentre si scrive i totali si aggiornano subito. Un passo di Annulla nasce
    /// a ogni pausa di un secondo e quando si esce dal campo.
    func type(_ change: (inout EditorQuote) -> Void) {
        let before = quote
        apply(change)
        guard quote != before else { return }
        if editing == nil { editing = (nil, before) }
        if !redoSteps.isEmpty { redoSteps.removeAll() }
        scheduleSave()
        typingTask?.cancel()
        typingTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled, let self, let editing = self.editing else { return }
            commitEditing()
            self.editing = (editing.field, quote)
        }
    }

    func beginEditing(_ field: EditorField) {
        focusLeft(for: field)
        commitEditing()
        editing = (field, quote)
    }

    /// Nessun campo ha più il cursore.
    func endEditing() {
        focusLeft(for: nil)
        commitEditing()
    }

    func commitEditing() {
        typingTask?.cancel()
        guard let editing else { return }
        self.editing = nil
        if quote != editing.before { registerUndo(editing.field?.undoName ?? "Modifica", before: editing.before) }
    }

    // MARK: Correzione automatica

    /// Una correzione appena fatta, per dirlo e lasciar tornare indietro.
    struct Correction: Equatable {
        let id = UUID()
        let field: EditorField
        let before: String, after: String
    }

    private(set) var correction: Correction?
    @ObservationIgnored private var focused: EditorField?
    @ObservationIgnored private var corrections: [EditorField: Task<Void, Never>] = [:]
    /// Descrizioni già corrette che aspettano l'uscita dal campo: riscriverle prima sposterebbe il cursore.
    @ObservationIgnored private var waitingCorrections: [EditorField: Correction] = [:]

    private func text(of field: EditorField) -> String? {
        switch field {
        case .title: quote.title
        case .notes: quote.notes
        case .item(let id, .description): locate(id)?.item.description
        default: nil
        }
    }

    /// Si è scritto in un campo: dopo qualche secondo senza tasti si rilegge.
    private func typed(in field: EditorField) {
        corrections[field]?.cancel()
        waitingCorrections[field] = nil
        guard AutoCorrect.isOn(for: field), let original = text(of: field), AutoCorrect.accepts(original) else { return }
        corrections[field] = Task { [weak self] in
            try? await Task.sleep(for: .seconds(WritingPrefs.shared.delay))
            guard !Task.isCancelled else { return }
            let new = await AutoCorrect.correct(original, withAI: self?.sync != nil)
            guard !Task.isCancelled, let self, new != original, !isReadOnly, text(of: field) == original else { return }
            let correction = Correction(field: field, before: original, after: new)
            if case .item = field, focused == field { waitingCorrections[field] = correction } else { apply(correction) }
        }
    }

    private func focusLeft(for new: EditorField?) {
        focused = new
        for (field, correction) in waitingCorrections where field != new {
            waitingCorrections[field] = nil
            if text(of: field) == correction.before { apply(correction) }
        }
    }

    private func apply(_ correction: Correction) {
        // Nel campo dove si sta scrivendo il cursore resta al suo posto.
        let editor = focused == correction.field ? NSApp.keyWindow?.firstResponder as? NSTextView : nil
        if let editor, editor.hasMarkedText() { return typed(in: correction.field) }
        let caret = editor.flatMap { $0.string == correction.before ? $0.selectedRange().location : nil }
        replace(correction.field, with: correction.after, "Correzione automatica")
        self.correction = correction
        guard let editor, let caret else { return }
        Task {
            try? await Task.sleep(for: .milliseconds(20))
            guard editor.string == correction.after else { return }
            editor.setSelectedRange(NSRange(location: AutoCorrect.caret(caret, from: correction.before, to: correction.after), length: 0))
        }
    }

    /// «Annulla» sull'avviso: torna com'era e non si corregge più.
    func keepOriginal(_ correction: Correction) {
        AutoCorrect.kept.insert(correction.before)
        guard text(of: correction.field) == correction.after else { return }
        replace(correction.field, with: correction.before, "Annulla correzione")
    }

    private func replace(_ field: EditorField, with text: String, _ name: String) {
        let isEditing = editing != nil, current = editing?.field
        perform(name) { quote in
            switch field {
            case .title: quote.title = text
            case .notes: quote.notes = text
            case .item(let id, _): Self.withItem(id, in: &quote) { $0.description = text }
            default: break
            }
        }
        if isEditing { editing = (current, quote) }
    }

    // MARK: Prezzo suggerito mentre si scrive

    /// Le proposte aperte, per voce.
    private(set) var priceHints: [String: Assistant.Suggestion] = [:]
    @ObservationIgnored private var ignoredHints: Set<String> = []
    @ObservationIgnored private var hintTask: Task<Void, Never>?
    @ObservationIgnored private static var lastHint = Date.distantPast

    /// Come sul sito: due secondi dopo aver scritto una voce che non ha ancora un prezzo.
    private func suggestPrice(for id: String) {
        hintTask?.cancel()
        guard sync != nil, WritingPrefs.shared.suggestsPrices, store.company.isAIEnabled, !ignoredHints.contains(id) else { return }
        hintTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled, let self, !isReadOnly, let item = locate(id)?.item,
                  item.unitPrice == 0 || item.unit == "n°", Date.now.timeIntervalSince(Self.lastHint) > 4 else { return }
            let text = RichText.plain(item.description).trimmingCharacters(in: .whitespacesAndNewlines)
            guard text.count >= 10 else { return }
            Self.lastHint = .now
            guard let hint = try? await Assistant.suggestion(for: text), hint.isReliable, !Task.isCancelled, locate(id) != nil else { return }
            withAnimation(Motion.smooth) { priceHints[id] = hint }
        }
    }

    func useHint(_ id: String, fullText: Bool = false) {
        guard let hint = priceHints[id] else { return }
        updateItem(id, "Prezzo suggerito") { item in
            if let text = fullText ? hint.improvedDescription : hint.shortLabel, !text.isEmpty { item.description = text }
            item.unit = hint.unitOfMeasure
            item.unitPrice = hint.unitPrice
            if let quantity = hint.suggestedQuantity, quantity > 0, item.quantity <= 1 { item.quantity = quantity }
        }
        closeHint(id)
    }

    func closeHint(_ id: String, forGood: Bool = false) {
        if forGood { ignoredHints.insert(id) }
        withAnimation(Motion.smooth) { priceHints[id] = nil }
    }

    func stopHints() {
        WritingPrefs.shared.suggestsPrices = false
        withAnimation(Motion.smooth) { priceHints = [:] }
    }

    // MARK: Annulla e Ripristina

    private struct UndoStep {
        let name: String
        let quote: EditorQuote
    }

    var canUndo: Bool { undoName != nil }
    var canRedo: Bool { redoName != nil }

    private func historyChanged() {
        let isTyping = editing.map { $0.before != quote } ?? false
        let undo = isReadOnly ? nil : isTyping ? (editing?.field?.undoName ?? "Modifica") : undoSteps.last?.name
        let redo = isReadOnly || isTyping ? nil : redoSteps.last?.name
        if undo != undoName { undoName = undo }
        if redo != redoName { redoName = redo }
    }

    func undo() { step(from: \.undoSteps, to: \.redoSteps) }
    func redo() { step(from: \.redoSteps, to: \.undoSteps) }

    private func step(from: ReferenceWritableKeyPath<QuoteEditorModel, [UndoStep]>,
                      to: ReferenceWritableKeyPath<QuoteEditorModel, [UndoStep]>) {
        let field = editing?.field
        commitEditing()
        guard !isReadOnly, let last = self[keyPath: from].popLast() else { return }
        self[keyPath: to].append(UndoStep(name: last.name, quote: quote))
        quote = quote.withContent(of: last.quote)
        // Il cursore resta nel campo: si riparte da qui.
        if let field { editing = (field, quote) }
        scheduleSave()
    }

    private func registerUndo(_ name: String, before: EditorQuote) {
        undoSteps.append(UndoStep(name: name, quote: before))
        if undoSteps.count > 200 { undoSteps.removeFirst() }
        redoSteps.removeAll()
    }

    /// Uscendo dal preventivo si salva; la storia resta finché l'app è aperta.
    func close() {
        endEditing()
        saveNow()
    }

    /// Domanda all'assistente. L'attesa sta qui: cambiando linguetta la risposta arriva lo stesso.
    func ask(_ question: String) {
        chat.append(ChatMessage(text: question, isUser: true))
        isAssistantThinking = true
        Task {
            let answer: String
            if sync == nil {
                try? await Task.sleep(for: .seconds(1.4))
                answer = AssistantSamples.answer(to: question)
            } else {
                do { answer = try await Assistant.ask(chat) } catch { answer = error.localizedDescription }
            }
            withAnimation(Motion.smooth) {
                isAssistantThinking = false
                chat.append(ChatMessage(text: answer, isUser: false))
            }
        }
    }

    // MARK: Salvataggio

    private func scheduleSave() {
        if saveState != .saving { saveState = .saving }
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(700))
            guard !Task.isCancelled else { return }
            self?.saveNow()
        }
    }

    func saveNow() {
        saveTask?.cancel()
        store.updateSummary(from: quote)
        if sync == nil { return saveState = .saved }
        if Connection.shared.isOffline { keepOnMac() } else { push() }
    }

    /// Salva su questo Mac quello che il server non ha ancora.
    func keepOnMac() {
        guard let sync else { return }
        sync.keepOnMac(quote)
        // Tornati com'era salvato (⌘Z): non resta niente in attesa.
        guard hasUnsavedChanges else {
            if saveState != .saved { saveState = .saved }
            return
        }
        // «Visualizza come» non lascia niente sul Mac.
        saveState = Shelf.shared.hasDraft(quote.id) ? .kept : .failed("Sei senza connessione: riprovo da solo.")
        retryLater()
    }

    var hasUnsavedChanges: Bool { sync.map { !$0.isSaved(quote) } ?? false }

    /// Un salvataggio alla volta: quello che si scrive intanto parte subito dopo.
    private func push(evenIfBusy: Bool = false) {
        guard let sync, saving == nil, evenIfBusy || directRequests == 0 else { return }
        guard !sync.isSaved(quote) else { return saveState = .saved }
        saveState = .saving
        saving = Task {
            do {
                try await sync.save(quote)
                saving = nil
                store.hasNews = true
                sync.keepOnMac(quote)
                push(evenIfBusy: evenIfBusy)
            } catch {
                saving = nil
                if case ServerError.offline = error { keepOnMac() } else { saveState = .failed(error.localizedDescription) }
                throw error
            }
        }
    }

    /// Senza connessione si riprova da soli.
    private func retryLater() {
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(10))
            guard !Task.isCancelled, let self else { return }
            // Con la connessione che manca ci pensa `DataStore.backOnline`.
            if !Connection.shared.isOffline { push() }
        }
    }

    /// Aspetta che sia tutto sul server; se non ci riesce lo dice con un errore.
    func flush() async throws {
        guard sync != nil else { return }
        commitEditing()
        saveTask?.cancel()
        while saving != nil || hasUnsavedChanges {
            push(evenIfBusy: true)
            do { try await saving?.value } catch ServerError.offline where Connection.waits {
                try await Connection.shared.wait()
            }
        }
        saveState = .saved
    }

    /// Rilegge il preventivo dal server, se qui non c'è niente in sospeso.
    func refresh(discardingChanges: Bool = false) async {
        guard let sync else { return }
        let before = quote
        func isQuiet() -> Bool { saving == nil && directRequests == 0 && quote == before && (discardingChanges || !hasUnsavedChanges) }
        guard isQuiet(), let detail = try? await Server.shared.get("/api/quotes/\(before.id)", as: Wire.Detail.self), isQuiet() else { return }
        var new = detail.quote
        new.survey = quote.survey
        new.surveyImages = quote.surveyImages
        // Se intanto l'ha cambiato qualcun altro, i passi di Annulla non valgono più.
        if discardingChanges || !sync.isSaved(new) {
            editing = editing.map { ($0.field, new) }
            undoSteps.removeAll()
            redoSteps.removeAll()
        }
        sync.replace(with: detail)
        sync.keepOnMac(new)
        if new != quote { withAnimation(Motion.smooth) { quote = new } }
        saveState = .saved
        store.updateSummary(from: quote)
    }

    // MARK: Azioni che partono subito (non si annullano con ⌘Z)

    /// Prima si salva quello che manca, poi parte la richiesta.
    private func direct(_ change: (inout EditorQuote) -> Void, _ request: @escaping @MainActor (String) async throws -> Void) {
        guard store.allowsWriting() else { return }
        commitEditing()
        apply(change)
        store.updateSummary(from: quote)
        guard sync != nil else { return }
        directRequests += 1
        store.send { [self] in
            defer {
                directRequests -= 1
                push()
            }
            try await flush()
            try await request("/api/quotes/\(quote.id)")
        }
    }

    /// Come sul sito: cambiare stato rimette il blocco automatico.
    func setStatus(_ status: QuoteStatus) {
        guard status != quote.status else { return }
        direct {
            $0.status = status
            $0.lockOverride = false
        } _: { [store] path in
            try await Server.shared.send("PATCH", path + "/status", ["status": status.rawValue])
            // Il cantiere nasce o si archivia da solo.
            Task {
                await self.refresh()
                await store.reloadSites()
            }
        }
    }

    func statusChangedOutside(_ status: QuoteStatus) {
        guard quote.status != status else { return }
        quote.status = status
        quote.lockOverride = false
    }

    /// Il cliente ha cambiato nome, o è stato eliminato, dalla pagina Clienti.
    func clientChangedOutside(_ client: ClientRecord?) {
        guard quote.clientName != client?.name || quote.clientID != client?.id else { return }
        quote.clientID = client?.id
        quote.clientName = client?.name
        sync?.clientChanged(client)
    }

    /// Come sul server: un «inviato» lo sblocca chiunque, il resto solo un amministratore.
    var canUnlock: Bool { !store.isReadOnly && (quote.lock == .sent || isAdmin) }
    private var isAdmin: Bool { (store.user(store.viewedUserID) ?? store.me).role == .admin }
    /// Un blocco a mano è dell'amministratore; rimettere quello automatico lo può fare chiunque.
    var canLock: Bool { !store.isReadOnly && (canRelock || isAdmin) }

    func unlock() {
        guard canUnlock else { return }
        direct {
            // Un blocco a mano può coprire quello automatico, che allora resta.
            if $0.isLocked { $0.isLocked = false } else { $0.lockOverride = true }
            $0.unlockRequestedAt = nil
        } _: { path in try await Server.shared.send("PATCH", path + "/unlock") }
    }

    func lock() {
        direct {
            if self.canRelock { $0.lockOverride = false } else { $0.isLocked = true }
        } _: { path in try await Server.shared.send("PATCH", path + "/lock") }
    }

    /// Chi non può sbloccare lo chiede agli amministratori.
    func requestUnlock() {
        direct { $0.unlockRequestedAt = .now } _: { path in try await Server.shared.send("POST", path + "/unlock-request") }
    }

    func refuseUnlock() {
        direct { $0.unlockRequestedAt = nil } _: { path in try await Server.shared.send("DELETE", path + "/unlock-request") }
    }

    /// Annullare un'accettazione o un rifiuto: solo gli amministratori, come sul server.
    var canRevokeSignature: Bool {
        !store.isReadOnly && isAdmin && head.signature != nil && (head.status == .accepted || head.status == .rejected)
    }

    /// Via la firma e il link: il preventivo torna «Inviato» e si può rimandare.
    func revokeSignature() {
        guard canRevokeSignature else { return }
        direct {
            $0.signature = nil
            $0.status = .sent
            $0.lockOverride = false
            $0.publicLinkActive = false
            $0.publicLinkExpiry = nil
        } _: { [store] path in
            try await Server.shared.send("DELETE", path + "/signature")
            Task {
                await self.refresh()
                await store.reloadSites()
            }
        }
    }

    // MARK: Link per il cliente

    struct PublicLink: Decodable, Sendable { let url: String, pin: String, expiresAt: String }

    /// Un link nuovo: il PIN si vede solo adesso.
    func createLink(days: Int) async throws -> PublicLink {
        guard store.allowsWriting() else { throw CancellationError() }
        var link = PublicLink(url: "https://esempio.it/p/prova", pin: "482913", expiresAt: "")
        if sync != nil {
            try await flush()
            link = try await Server.shared.send("POST", "/api/quotes/\(quote.id)/public-link", ["days": days], as: PublicLink.self)
        }
        quote.publicLinkActive = true
        quote.publicLinkExpiry = ServerDate.parse(link.expiresAt) ?? Date.now.addingTimeInterval(Double(days) * 86_400)
        store.updateSummary(from: quote)
        return link
    }

    func revokeLink() {
        direct {
            $0.publicLinkActive = false
            $0.publicLinkExpiry = nil
        } _: { path in try await Server.shared.send("DELETE", path + "/public-link") }
    }

    /// L'indirizzo del link attivo, da copiare.
    func linkAddress() async throws -> String {
        struct Reply: Decodable, Sendable { struct Link: Decodable, Sendable { let url: String? }; let link: Link }
        guard sync != nil else { return "https://esempio.it/p/prova" }
        let reply = try await Server.shared.get("/api/quotes/\(quote.id)/email", as: Reply.self)
        guard let url = reply.link.url else { throw ServerError.message("Il link non è più attivo.", status: 0) }
        return url
    }

    // MARK: Sopralluogo e foto

    func loadSurvey() async {
        guard sync != nil, directRequests == 0,
              let survey = try? await Server.shared.get("/api/quotes/\(quote.id)/survey-board", as: Wire.Survey.self), directRequests == 0 else { return }
        withAnimation(Motion.smooth) {
            quote.logistics = survey.logistics
            quote.survey = survey.surveyNotes
            quote.surveyImages = survey.images
        }
    }

    func setLogistics(_ level: Int?) {
        direct { $0.logistics = level } _: { path in try await Server.shared.send("PATCH", path + "/survey-board", ["logistics": level]) }
    }

    func addSurveyNote(_ text: String, author: String) {
        direct { $0.survey.insert(SurveyNote(id: newID(), text: text, author: author, date: .now), at: 0) } _: { path in
            try await Server.shared.send("POST", path + "/survey-board/notes", ["body": text])
            Task { await self.loadSurvey() }
        }
    }

    func deleteSurveyNote(_ id: String) {
        direct { $0.survey.removeAll { $0.id == id } } _: { path in try await Server.shared.send("DELETE", path + "/survey-board/notes/\(id)") }
    }

    /// Le foto compaiono quando sono arrivate. `item` nullo = foto del sopralluogo.
    func addPhotos(_ files: [URL], to item: String?) async {
        guard store.allowsWriting() else { return }
        await Account.reporting {
            for file in files {
                var image = ItemImage(url: file)
                if sync != nil {
                    let photo = try await PhotoFile.jpeg(file, maxBytes: 4_000_000)
                    let name = file.deletingPathExtension().lastPathComponent + ".jpg", type = "image/jpeg"
                    let reply: Data
                    if let item {
                        try await flush()
                        reply = try await Server.shared.upload("/api/upload", photo, name: name, type: type, fields: ["quoteId": quote.id, "itemId": item])
                    } else {
                        reply = try await Server.shared.upload("/api/quotes/\(quote.id)/photos", photo, name: name, type: type)
                    }
                    let new = try JSONDecoder().decode(UploadedPhoto.self, from: reply)
                    image = ItemImage(id: new.id, url: new.url.flatMap(URL.init) ?? new.cloudinaryUrl.flatMap(URL.init))
                }
                withAnimation(Motion.smooth) {
                    if let item { Self.withItem(item, in: &quote) { $0.images.append(image) } } else { quote.surveyImages.append(image) }
                }
            }
        }
    }

    private struct UploadedPhoto: Decodable { let id: String, url: String?, cloudinaryUrl: String? }

    func deletePhoto(_ id: String, from item: String?) {
        direct {
            if let item { Self.withItem(item, in: &$0) { $0.images.removeAll { $0.id == id } } } else { $0.surveyImages.removeAll { $0.id == id } }
        } _: { path in
            try await Server.shared.send("DELETE", path + (item.map { "/items/\($0)/images/\(id)" } ?? "/photos/\(id)"))
        }
    }

    // MARK: Documenti

    /// PDF, Excel, CSV o JSON: li prepara il server, identici a quelli di sempre.
    func export(_ format: String) async throws -> URL {
        guard sync != nil else { throw ServerError.message("Nella dimostrazione i documenti non si creano: servono i dati del server.", status: 0) }
        if !store.isReadOnly { try await flush() }
        return try await Server.shared.download("/api/export/\(format)/\(quote.id)")
    }

    // MARK: Preventivi passati

    /// Le voci già scritte negli altri preventivi.
    var pastItems: [PastItem] { store.pastItems.filter { $0.quoteID != quote.id } }

    // MARK: Sezioni

    func section(_ id: String) -> EditorSection? { quote.sections.first { $0.id == id } }

    @discardableResult
    func addSection(optional: Bool) -> String {
        let used = Set(quote.sections.map(\.code))
        let code = QuoteOptions.sectionCodes.first { !used.contains($0) } ?? "Z"
        let section = EditorSection.new(code: code, optional: optional)
        perform(optional ? "Nuova sezione opzionale" : "Nuova sezione") { quote in
            // Le opzionali stanno in fondo, come sul sito.
            let end = quote.sections.firstIndex(where: \.isOptional) ?? quote.sections.endIndex
            quote.sections.insert(section, at: optional ? quote.sections.endIndex : end)
        }
        return section.id
    }

    func updateSection(_ id: String, _ name: String, _ change: (inout EditorSection) -> Void) {
        perform(name) { quote in
            guard let index = quote.sections.firstIndex(where: { $0.id == id }) else { return }
            change(&quote.sections[index])
        }
    }

    /// Le opzionali restano sempre dopo le altre.
    func setOptional(_ id: String, _ optional: Bool) {
        perform(optional ? "Segna come opzionale" : "Rimuovi opzionale") { quote in
            guard let index = quote.sections.firstIndex(where: { $0.id == id }) else { return }
            var section = quote.sections.remove(at: index)
            section.isOptional = optional
            section.isOptionalIncluded = false
            let end = quote.sections.firstIndex(where: \.isOptional) ?? quote.sections.endIndex
            quote.sections.insert(section, at: end)
        }
    }

    func deleteSection(_ id: String) {
        perform("Elimina sezione") { $0.sections.removeAll { $0.id == id } }
    }

    // MARK: Voci

    /// Aggiunge una voce dopo `itemID` (o in fondo) e ne torna l'id, per metterci il cursore.
    @discardableResult
    func addItem(to sectionID: String, after itemID: String? = nil, _ item: EditorItem = .new()) -> String {
        perform("Nuova voce") { quote in
            guard let s = quote.sections.firstIndex(where: { $0.id == sectionID }) else { return }
            let items = quote.sections[s].items
            let index = itemID.flatMap { id in items.firstIndex { $0.id == id } }.map { $0 + 1 } ?? items.endIndex
            quote.sections[s].items.insert(item, at: index)
        }
        return item.id
    }

    func updateItem(_ id: String, _ name: String, _ change: (inout EditorItem) -> Void) {
        perform(name) { Self.withItem(id, in: &$0, change) }
    }

    @discardableResult
    func duplicateItem(_ id: String) -> String? {
        guard let (section, item) = locate(id) else { return nil }
        return addItem(to: section.id, after: id, item.copied())
    }

    func deleteItem(_ id: String) {
        perform("Elimina voce") { quote in
            for index in quote.sections.indices { quote.sections[index].items.removeAll { $0.id == id } }
        }
    }

    /// Spostamento col trascinamento, anche da una sezione all'altra.
    func moveItems(_ ids: [String], toSection sectionID: String, before target: String?) {
        guard target.map(ids.contains) != true else { return }
        perform("Sposta voce") { quote in
            let moved = ids.compactMap { id in quote.sections.lazy.flatMap(\.items).first { $0.id == id } }
            for index in quote.sections.indices { quote.sections[index].items.removeAll { ids.contains($0.id) } }
            guard let s = quote.sections.firstIndex(where: { $0.id == sectionID }) else { return }
            let index = target.flatMap { id in quote.sections[s].items.firstIndex { $0.id == id } }
                ?? quote.sections[s].items.endIndex
            quote.sections[s].items.insert(contentsOf: moved, at: index)
        }
    }

    /// Su o giù di un posto, da tastiera e dal menu (⌥⌘↑ ⌥⌘↓).
    func nudgeItem(_ id: String, by offset: Int) {
        guard let (section, _) = locate(id), let index = section.items.firstIndex(where: { $0.id == id }),
              section.items.indices.contains(index + offset) else { return }
        updateSection(section.id, "Sposta voce") { $0.items.swapAt(index, index + offset) }
    }

    /// Trascinamento di una sezione. Le opzionali restano sempre in fondo.
    func moveSections(_ ids: [String], before target: String?) {
        guard target.map(ids.contains) != true else { return }
        perform("Sposta sezione") { quote in
            let moved = quote.sections.filter { ids.contains($0.id) }
            quote.sections.removeAll { ids.contains($0.id) }
            let index = target.flatMap { id in quote.sections.firstIndex { $0.id == id } } ?? quote.sections.endIndex
            quote.sections.insert(contentsOf: moved, at: index)
            quote.sections = quote.sections.filter { !$0.isOptional } + quote.sections.filter(\.isOptional)
        }
    }

    func nudgeSection(_ id: String, by offset: Int) {
        guard canNudgeSection(id, by: offset), let index = quote.sections.firstIndex(where: { $0.id == id }) else { return }
        perform("Sposta sezione") { $0.sections.swapAt(index, index + offset) }
    }

    func canNudgeSection(_ id: String, by offset: Int) -> Bool {
        guard let index = quote.sections.firstIndex(where: { $0.id == id }),
              quote.sections.indices.contains(index + offset) else { return false }
        return quote.sections[index].isOptional == quote.sections[index + offset].isOptional
    }

    func locate(_ itemID: String) -> (section: EditorSection, item: EditorItem)? {
        for section in quote.sections {
            if let item = section.items.first(where: { $0.id == itemID }) { return (section, item) }
        }
        return nil
    }

    // MARK: Collegamenti per i campi (scrittura diretta, senza passo di Annulla)

    // Sezioni e voci leggono il valore che hanno già in mano, non il preventivo:
    // così una lettera ridisegna solo la sua riga.

    func binding<Value>(_ keyPath: WritableKeyPath<EditorQuote, Value>) -> Binding<Value> {
        Binding { self.head[keyPath: keyPath] } set: { value in
            let before = self.quote
            self.type { $0[keyPath: keyPath] = value }
            guard self.quote != before else { return }
            if keyPath == \EditorQuote.title { self.typed(in: .title) } else if keyPath == \EditorQuote.notes { self.typed(in: .notes) }
        }
    }

    func binding<Value>(section: EditorSection, _ keyPath: WritableKeyPath<EditorSection, Value>) -> Binding<Value> {
        let id = section.id
        return Binding { section[keyPath: keyPath] } set: { value in
            self.type { quote in
                guard let index = quote.sections.firstIndex(where: { $0.id == id }) else { return }
                quote.sections[index][keyPath: keyPath] = value
            }
        }
    }

    func binding<Value>(item: EditorItem, _ keyPath: WritableKeyPath<EditorItem, Value>) -> Binding<Value> {
        let id = item.id
        return Binding { item[keyPath: keyPath] } set: { value in
            let before = self.quote
            self.type { Self.withItem(id, in: &$0) { $0[keyPath: keyPath] = value } }
            guard keyPath == \EditorItem.description, self.quote != before else { return }
            self.typed(in: .item(id, .description))
            self.suggestPrice(for: id)
        }
    }

    private static func withItem(_ id: String, in quote: inout EditorQuote, _ change: (inout EditorItem) -> Void) {
        for s in quote.sections.indices {
            if let i = quote.sections[s].items.firstIndex(where: { $0.id == id }) {
                change(&quote.sections[s].items[i])
                return
            }
        }
    }
}

private extension EditorQuote {
    /// Annulla riporta indietro solo quello che si scrive nell'editor: stato, blocco,
    /// link, firma, sopralluogo e foto restano quelli di adesso.
    func withContent(of old: EditorQuote) -> EditorQuote {
        var new = self
        new.title = old.title
        new.clientID = old.clientID
        new.clientName = old.clientName
        new.siteAddress = old.siteAddress
        new.validUntil = old.validUntil
        new.vatRate = old.vatRate
        new.discountType = old.discountType
        new.discountValue = old.discountValue
        new.notes = old.notes
        new.paymentTerms = old.paymentTerms
        let images = Dictionary(uniqueKeysWithValues: sections.flatMap(\.items).map { ($0.id, $0.images) })
        new.sections = old.sections
        for s in new.sections.indices {
            // Una voce eliminata si è portata via le sue foto.
            for i in new.sections[s].items.indices { new.sections[s].items[i].images = images[new.sections[s].items[i].id] ?? [] }
        }
        return new
    }
}
