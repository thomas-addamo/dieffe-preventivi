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
    enum SaveState { case saved, saving }

    /// Tutto il preventivo. Chi lo legge si ridisegna a ogni lettera: solo la
    /// pagina e il riepilogo; gli altri leggono `head`, `isReadOnly`, `hasSections`.
    private(set) var quote: EditorQuote { didSet { quoteChanged() } }
    /// Il preventivo senza le sezioni: cambia solo quando cambia l'intestazione.
    private(set) var head: EditorQuote
    private(set) var isReadOnly: Bool
    private(set) var hasSections: Bool
    /// Oltre 30 voci le righe lontane dallo schermo si smontano.
    private(set) var isLong: Bool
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

    init(_ quote: EditorQuote, store: DataStore) {
        self.quote = quote
        self.store = store
        head = Self.head(quote)
        isReadOnly = quote.lock != nil
        hasSections = !quote.sections.isEmpty
        isLong = Self.isLong(quote)
    }

    private static func isLong(_ quote: EditorQuote) -> Bool { quote.sections.reduce(0) { $0 + $1.items.count } > 30 }

    private static func head(_ quote: EditorQuote) -> EditorQuote {
        var head = quote
        head.sections = []
        return head
    }

    /// Scrive solo ciò che è cambiato davvero: chi guarda il resto non si ridisegna.
    private func quoteChanged() {
        let head = Self.head(quote)
        if head != self.head { self.head = head }
        let isReadOnly = quote.lock != nil
        if isReadOnly != self.isReadOnly { self.isReadOnly = isReadOnly }
        if hasSections == quote.sections.isEmpty { hasSections.toggle() }
        if isLong != Self.isLong(quote) { isLong.toggle() }
        historyChanged()
    }

    /// Si può ribloccare a mano un blocco automatico tolto prima.
    var canRelock: Bool { quote.lockOverride && (quote.status == .sent || quote.status == .rejected) }

    // MARK: Modifiche

    /// Un'azione intera: un passo di Annulla.
    func perform(_ name: String, _ change: (inout EditorQuote) -> Void) {
        commitEditing()
        let before = quote
        change(&quote)
        guard quote != before else { return }
        registerUndo(name, before: before)
        scheduleSave()
    }

    /// Mentre si scrive i totali si aggiornano subito. Un passo di Annulla nasce
    /// a ogni pausa di un secondo e quando si esce dal campo.
    func type(_ change: (inout EditorQuote) -> Void) {
        let before = quote
        change(&quote)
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
        commitEditing()
        editing = (field, quote)
    }

    func commitEditing() {
        typingTask?.cancel()
        guard let editing else { return }
        self.editing = nil
        if quote != editing.before { registerUndo(editing.field?.undoName ?? "Modifica", before: editing.before) }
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
        let undo = isTyping ? (editing?.field?.undoName ?? "Modifica") : undoSteps.last?.name
        let redo = isTyping ? nil : redoSteps.last?.name
        if undo != undoName { undoName = undo }
        if redo != redoName { redoName = redo }
    }

    func undo() { step(from: \.undoSteps, to: \.redoSteps) }
    func redo() { step(from: \.redoSteps, to: \.undoSteps) }

    private func step(from: ReferenceWritableKeyPath<QuoteEditorModel, [UndoStep]>,
                      to: ReferenceWritableKeyPath<QuoteEditorModel, [UndoStep]>) {
        let field = editing?.field
        commitEditing()
        guard let last = self[keyPath: from].popLast() else { return }
        self[keyPath: to].append(UndoStep(name: last.name, quote: quote))
        quote = last.quote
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
        commitEditing()
        saveNow()
    }

    /// Domanda all'assistente. L'attesa sta qui: cambiando linguetta la risposta arriva lo stesso.
    func ask(_ question: String) {
        chat.append(ChatMessage(text: question, isUser: true))
        isAssistantThinking = true
        Task {
            try? await Task.sleep(for: .seconds(1.4))
            withAnimation(Motion.smooth) {
                isAssistantThinking = false
                chat.append(ChatMessage(text: AssistantSamples.answer(to: question), isUser: false))
            }
        }
    }

    // MARK: Salvataggio (finto: nel prototipo aggiorna l'elenco)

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
        saveState = .saved
    }

    // MARK: Stato e blocco

    /// Come sul sito: cambiare stato rimette il blocco automatico.
    func setStatus(_ status: QuoteStatus) {
        perform("Stato") {
            $0.status = status
            $0.lockOverride = false
        }
    }

    func statusChangedOutside(_ status: QuoteStatus) {
        guard quote.status != status else { return }
        quote.status = status
        quote.lockOverride = false
    }

    /// Il cliente ha cambiato nome, o è stato eliminato, dalla pagina Clienti.
    func clientChangedOutside(_ name: String?) {
        guard quote.clientName != name else { return }
        quote.clientName = name
    }

    func unlock() {
        perform("Sblocca") {
            $0.isLocked = false
            $0.lockOverride = true
        }
    }

    func lock() {
        perform("Blocca") {
            if $0.lockOverride, $0.status == .sent || $0.status == .rejected { $0.lockOverride = false } else { $0.isLocked = true }
        }
    }

    // MARK: Listino

    func isInPriceList(_ itemID: String) -> Bool { store.savedPrices[itemID] != nil }

    /// Il segnalibro della voce: la mette nel listino, nella categoria giusta, o
    /// la toglie. La voce del preventivo resta com'è. Torna `true` se ora è nel listino.
    @discardableResult
    func togglePriceList(_ item: EditorItem) -> Bool {
        if let saved = store.savedPrices[item.id] {
            // Se era già nel listino (o ormai è usata altrove) si toglie solo il segnalibro.
            store.savedPrices[item.id] = nil
            if saved == "voce-\(item.id)", !store.savedPrices.values.contains(saved) { store.deletePrices([saved]) }
            return false
        }
        let text = RichText.plain(item.description).trimmingCharacters(in: .whitespacesAndNewlines)
        if let twin = store.prices.first(where: { $0.unit == item.unit && $0.price == item.unitPrice && $0.description == text }) {
            store.savedPrices[item.id] = twin.id
            return true
        }
        let price = PriceItem(id: "voce-\(item.id)", description: text, unit: item.unit, price: item.unitPrice,
                              category: PriceCategory.canonical(nil, description: text), source: .learned,
                              lastUsedAt: .now, usageCount: 1)
        store.savePrice(price)
        store.savedPrices[item.id] = price.id
        return true
    }

    /// Nell'editor si scelgono solo le voci attive.
    var priceList: [PriceItem] { store.activePrices }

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
        Binding { self.head[keyPath: keyPath] } set: { value in self.type { $0[keyPath: keyPath] = value } }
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
            self.type { Self.withItem(id, in: &$0) { $0[keyPath: keyPath] = value } }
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
