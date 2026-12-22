import SwiftUI

/// Editor del preventivo (PROGETTO.md §7.4): la disposizione dell'app di oggi,
/// con la cornice del Mac.
///
///     ‹  Titolo · codice · Salvato        ● Stato  [condividi esporta sopralluogo cantiere ⋯]  [pannello]
///     ─ avviso in vetro (bloccato, lavoro extra, extra collegati)
///     intestazione                                                   │ Riepilogo · Sopralluogo · Assistente
///     sezione A: voci                                                │ totali
///     + Aggiungi sezione   + Aggiungi sezione opzionale              │
///     Firma del cliente                                              │
struct QuoteEditorScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let model: QuoteEditorModel

    @State private var ui = EditorUI()
    @State private var metrics = EditorMetrics()
    // Non si ricordano: aprendo un preventivo, o passando alla sua scheda, a
    // destra c'è sempre il Riepilogo (Thomas, 2026-12-22).
    @State private var showInspector = true
    @State private var tab: InspectorTab = .summary
    @State private var showEmail = false
    @FocusState private var focus: EditorField?

    /// Senza le sezioni: così scrivere una voce non ridisegna barra, avvisi e menu.
    private var quote: EditorQuote { model.head }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView { EditorPage(model: model, ui: ui, focus: $focus, focused: model.isReadOnly ? nil : focus, metrics: metrics) }
                .onScrollPhaseChange { _, phase in HoverGate.shared.isScrolling = phase != .idle }
                .scrollEdgeEffectStyle(.soft, for: .top)
                .safeAreaBar(edge: .top, spacing: 0) { notices }
                .toast($ui.toast)
                .onChange(of: ui.pendingFocus) { _, target in
                    guard let target else { return }
                    ui.pendingFocus = nil
                    ui.awaitedItem = target.itemID
                    Task {
                        // Un attimo perché la riga nuova sia sullo schermo.
                        try? await Task.sleep(for: .milliseconds(60))
                        if let id = target.itemID {
                            withAnimation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion)) { proxy.scrollTo(id) }
                        }
                        focus = target
                        ui.awaitedItem = nil
                    }
                }
                .onChange(of: ui.pastSection) { _, id in if let id { proxy.scrollTo("footer-\(id)") } }
        }
        .background(Theme.pageFill)
        .onGeometryChange(for: EditorMetrics.self) { EditorMetrics(pageWidth: $0.size.width) } action: { metrics = $0 }
        .inspector(isPresented: $showInspector) {
            EditorInspector(model: model, ui: ui, focus: $focus, tab: $tab)
                .inspectorColumnWidth(min: 318, ideal: 318, max: 420)
        }
        .navigationTitle(quote.title.isEmpty ? "Senza titolo" : quote.title)
        .navigationSubtitle("\(quote.code) · \(saveLabel)")
        .toolbar { toolbar }
        .defaultFocus($focus, nil)
        .onAppear {
            guard let message = app.editorMessage else { return }
            app.editorMessage = nil
            say(message)
        }
        .task {
            // Appena creato: si comincia subito a scrivere la prima sezione.
            guard app.startsWritingQuote == quote.id else { return }
            app.startsWritingQuote = nil
            try? await Task.sleep(for: .milliseconds(350))
            if let first = model.quote.sections.first { ui.pendingFocus = .sectionTitle(first.id) }
        }
        .task {
            // Il Mac mette il cursore nel primo campo da solo: qui si apre per leggere.
            try? await Task.sleep(for: .milliseconds(50))
            if focus == .title, ui.pendingFocus == nil { focus = nil }
        }
        .onDisappear {
            HoverGate.shared.isScrolling = false
            model.close()
        }
        .onChange(of: focus) { _, field in focusChanged(field) }
        .onChange(of: app.tabExits) { open(.summary) }
        .onChange(of: model.isReadOnly) { _, readOnly in if readOnly { focus = nil } }
        .focusedSceneValue(\.editorCommands, commands)
        .sheet(isPresented: $ui.showPDF) { PDFPreviewSheet(quote: model) }
        .sheet(isPresented: $showEmail) { EmailSheet(model: model, sent: say) }
        .alert("Spostare «\(quote.code)» nel cestino?", isPresented: $ui.confirmTrash) {
            Button("Sposta nel cestino", role: .destructive) { app.moveToTrash([quote.id]) }
            Button("Annulla", role: .cancel) {}
        } message: {
            Text("Si può ripristinare per 30 giorni.")
        }
        .alert("Eliminare questa sezione e tutte le sue voci?", isPresented: deletingSection) {
            Button("Elimina", role: .destructive) {
                if let id = ui.sectionToDelete { animate { model.deleteSection(id) } }
            }
            Button("Annulla", role: .cancel) {}
        } message: {
            Text("Puoi tornare indietro con ⌘Z.")
        }
    }

    private var deletingSection: Binding<Bool> {
        Binding { ui.sectionToDelete != nil } set: { if !$0 { ui.sectionToDelete = nil } }
    }

    private var saveLabel: String {
        if app.store.isReadOnly { return "Sola lettura" }
        return switch model.saveState {
        case .saved: "Salvato"
        case .saving: "Salvataggio…"
        case .failed: "Non salvato"
        case .kept: "Salvato su questo Mac"
        }
    }

    private var isAdmin: Bool { app.isAdmin }

    /// Il server prepara il documento, poi si sceglie dove salvarlo.
    private func export(_ format: String) {
        Task {
            await Account.reporting {
                say("Preparo il documento…")
                let file = try await model.export(format)
                ui.toast = nil
                if FileSaver.save(file) { say("Documento salvato") }
            }
        }
    }

    private func animate(_ change: () -> Void) {
        withAnimation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion), change)
    }

    private func focusChanged(_ field: EditorField?) {
        guard let field else { return model.commitEditing() }
        model.beginEditing(field)
        switch field {
        case .item(let id, _):
            ui.activeItem = id
            ui.activeSection = model.locate(id)?.section.id
        case .sectionCode(let id), .sectionTitle(let id), .sectionNote(let id), .lumpSum(let id):
            ui.activeItem = nil
            ui.activeSection = id
        default: break
        }
    }

    private func addSection(optional: Bool) {
        animate {
            let id = model.addSection(optional: optional)
            ui.pendingFocus = .sectionTitle(id)
        }
    }

    // MARK: Avvisi

    @ViewBuilder
    private var notices: some View {
        let extras = app.extras(of: quote.id)
        GlassEffectContainer(spacing: 8) {
            VStack(spacing: 8) {
                if case .failed(let reason) = model.saveState {
                    NoticeBar(symbol: "exclamationmark.triangle.fill", tint: .red) {
                        Text("\(Text("Modifiche non salvate.").fontWeight(.semibold)) \(reason)").lineLimit(3)
                    } trailing: {
                        HStack(spacing: 6) {
                            Button("Riprova") { model.saveNow() }
                            Button("Scarta e ricarica") { Task { await model.refresh(discardingChanges: true) } }
                                .help("Torna all'ultima versione salvata")
                        }
                    }
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
                if let asked = quote.unlockRequestedAt, quote.lock != nil, isAdmin, model.canUnlock {
                    NoticeBar(symbol: "hand.raised.fill", tint: .blue) {
                        Text("\(Text("Chiesto lo sblocco").fontWeight(.semibold)) il \(Format.date(asked)).").lineLimit(2)
                    } trailing: {
                        HStack(spacing: 6) {
                            Button("Rifiuta") { animate { model.refuseUnlock() } }
                            Button("Sblocca") { animate { model.unlock() } }
                        }
                    }
                } else if let lock = quote.lock {
                    NoticeBar(symbol: "lock.fill", tint: .orange) {
                        Text("\(Text("\(lock.title).").fontWeight(.semibold)) \(lock.message)").lineLimit(3)
                    } trailing: {
                        if model.canUnlock {
                            Button("Sblocca", systemImage: "lock.open") { animate { model.unlock() } }
                        } else if !app.store.isReadOnly {
                            if quote.unlockRequestedAt == nil {
                                Button("Chiedi lo sblocco", systemImage: "hand.raised") {
                                    animate { model.requestUnlock() }
                                    say("Richiesta inviata all'amministratore")
                                }
                            } else {
                                Text("Sblocco richiesto").font(.df(.callout)).foregroundStyle(.secondary).padding(.trailing, 8)
                            }
                        }
                    }
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
                if quote.isExtra, let parentID = quote.parentID, let parent = app.quote(parentID) {
                    NoticeBar(symbol: "doc.badge.plus", tint: .orange) {
                        Text("\(Text("Lavoro extra").fontWeight(.semibold)) di \(parent.code), \(parent.title). L'importo è separato.")
                            .lineLimit(2)
                    } trailing: {
                        Button("Apri il principale") { app.openQuote(parentID) }
                    }
                }
                if !extras.isEmpty {
                    NoticeBar(symbol: "doc.badge.plus", tint: nil) {
                        HStack(spacing: 8) {
                            Text("Lavori extra").fontWeight(.semibold).fixedSize()
                            ScrollView(.horizontal) {
                                HStack(spacing: 6) {
                                    ForEach(extras) { extra in
                                        ExtraChip(extra: extra) { app.openQuote(extra.id) }
                                    }
                                }
                            }
                            .scrollIndicators(.hidden)
                        }
                    } trailing: {
                        Button("Nuovo", systemImage: "plus") { newExtra() }
                    }
                }
            }
        }
        .padding(.horizontal, metrics.margin)
        .animation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion), value: model.saveState)
        .padding(.top, hasNotices(extras) ? 8 : 0)
        .padding(.bottom, hasNotices(extras) ? 4 : 0)
        .frame(maxWidth: 1400)
    }

    private func hasNotices(_ extras: [QuoteSummary]) -> Bool {
        if case .failed = model.saveState { return true }
        return quote.lock != nil || quote.isExtra || !extras.isEmpty
    }

    private func newExtra() {
        app.openNewExtra(of: quote.id)
    }

    // MARK: Messaggio breve

    private func say(_ text: String) {
        withAnimation(Motion.resolve(Motion.glass, reduceMotion: reduceMotion)) { ui.toast = text }
    }

    // MARK: Barra

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .navigation) {
            Button(quote.isExtra ? "Lavori extra" : "Preventivi", systemImage: "chevron.left") {
                app.select(quote.isExtra ? .extra : .preventivi)
            }
            .help(quote.isExtra ? "Torna ai lavori extra" : "Torna ai preventivi")
        }
        ToolbarItem(placement: .primaryAction) {
            StatusMenu(model: model) {
                HStack(spacing: 6) {
                    Circle().fill(quote.status.color).frame(width: 8, height: 8)
                    Text(quote.status.label)
                    Image(systemName: "chevron.down").font(.system(size: 9, weight: .semibold)).foregroundStyle(.secondary)
                }
                .padding(.horizontal, 6)
            }
            .help("Cambia stato")
        }
        ToolbarSpacer(.fixed, placement: .primaryAction)
        ToolbarItemGroup(placement: .primaryAction) {
            ShareButton(model: model, say: say) { showEmail = true }
            Menu("Esporta", systemImage: "arrow.down.document") {
                Button("Anteprima PDF", systemImage: "eye") { ui.showPDF = true }
                Divider()
                Button("Excel (.xlsx)", systemImage: "tablecells") { export("excel") }
                Button("CSV", systemImage: "tablecells") { export("csv") }
                Button("JSON (backup)", systemImage: "curlybraces") { export("json") }
            }
            .help("Esporta (⌘E per il PDF)")
            Button("Sopralluogo", systemImage: "list.clipboard") { open(.survey) }
                .help("Note, foto e logistica del sopralluogo")
            Button("Cantiere", systemImage: "hammer") {
                if quote.status == .draft { say("Il cantiere si crea quando il preventivo viene inviato") } else { app.openSite(ofQuote: quote.id) }
            }
            .help("Vai al cantiere")
            Menu("Altre azioni", systemImage: "ellipsis") {
                Group {
                    if !quote.isExtra {
                        Button("Nuovo lavoro extra", systemImage: "doc.badge.plus") { newExtra() }
                        Button("Duplica preventivo…", systemImage: "plus.square.on.square") { app.quoteSheet = .duplicate(quote.id) }
                    }
                    if quote.lock != nil {
                        Button("Sblocca", systemImage: "lock.open") { animate { model.unlock() } }.disabled(!model.canUnlock)
                    } else {
                        Button("Blocca", systemImage: "lock") { animate { model.lock() } }.disabled(!model.canLock)
                    }
                    Divider()
                    Button("Sposta nel cestino", systemImage: "trash", role: .destructive) { ui.confirmTrash = true }
                }
                .disabled(app.store.isReadOnly)
            }
            .help("Altre azioni")
        }
        ToolbarSpacer(.fixed, placement: .primaryAction)
        ToolbarItem(placement: .primaryAction) {
            Button("Pannello", systemImage: "sidebar.right") { showInspector.toggle() }
                .help(showInspector ? "Nascondi il pannello (⌥⌘0)" : "Mostra il pannello (⌥⌘0)")
        }
    }

    private func open(_ target: InspectorTab) {
        tab = target
        showInspector = true
    }

    // MARK: Menu «Preventivo»

    private var commands: EditorCommands {
        // Si cercano quando si usa il comando: qui non si legge il preventivo intero.
        var section: String? { ui.activeSection.flatMap { model.section($0) }?.id ?? model.quote.sections.first?.id }
        var item: String? { ui.activeItem.flatMap { model.locate($0) }?.item.id }
        return EditorCommands(
            model: model, formatter: ui.formatter, isTyping: focus != nil,
            isReadOnly: model.isReadOnly, hasItem: ui.activeItem != nil, hasSection: model.hasSections,
            addItem: {
                guard let section else { return }
                animate {
                    let id = model.addItem(to: section, after: item)
                    ui.collapsedSections.remove(section)
                    ui.pendingFocus = .item(id, .description)
                }
            },
            pastItems: {
                guard let section else { return }
                ui.collapsedSections.remove(section)
                ui.pastSection = section
            },
            duplicateItem: {
                guard let item else { return }
                animate { if let id = model.duplicateItem(item) { ui.pendingFocus = .item(id, .description) } }
            },
            deleteItem: {
                guard let item else { return }
                focus = nil
                ui.activeItem = nil
                animate { model.deleteItem(item) }
            },
            moveItem: { offset in if let item { animate { model.nudgeItem(item, by: offset) } } },
            addSection: { addSection(optional: $0) },
            showPDF: { ui.showPDF = true },
            show: { open($0) },
            toggleInspector: { showInspector.toggle() })
    }
}

/// Al massimo 1400 punti, al centro.
private struct Centered: ViewModifier {
    func body(content: Content) -> some View { Column(maxWidth: 1400) { content } }
}

// MARK: - Pagina

/// Il foglio che scorre: intestazione, sezioni, firma. È l'unica parte, col
/// riepilogo, che guarda tutto il preventivo; ogni sezione si ridisegna da sola.
private struct EditorPage: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let model: QuoteEditorModel
    let ui: EditorUI
    let focus: EditorFocus
    let focused: EditorField?
    let metrics: EditorMetrics

    private var sections: [EditorSection] { model.quote.sections }

    var body: some View {
        Column(spacing: 16) {
            EditorHeader(model: model, focus: focus, fourAcross: metrics.fourAcross)
            ForEach(sections) { section in
                Column(spacing: 16) {
                    if section.id == firstOptional { optionalDivider.makesRoom("divider", ui.drag) }
                    EditorSectionCard(section: section, isReadOnly: model.isReadOnly, focused: focusedField(in: section),
                                      model: model, ui: ui, focus: focus, metrics: metrics)
                        .equatable()
                }
                .transition(.opacity.combined(with: .scale(0.98, anchor: .top)))
            }
            if !model.isReadOnly { addSectionButtons }
            SignatureCard(signature: model.head.signature)
        }
        .background { DragAnchor(drag: ui.drag) }
        .overlay(alignment: .topLeading) { DragLayer(model: model, ui: ui, metrics: metrics, focus: focus) }
        .coordinateSpace(.named(EditorDrag.space))
        .padding(.horizontal, metrics.margin)
        .padding(.top, 12)
        .padding(.bottom, 40)
        .modifier(Centered())
        // Un clic sul vuoto chiude il campo aperto.
        .background { Color.clear.contentShape(.rect).onTapGesture { focus.wrappedValue = nil } }
    }

    /// Alle altre sezioni non si dice nulla: non si devono ridisegnare.
    private func focusedField(in section: EditorSection) -> EditorField? {
        switch focused {
        case .item(let id, _): section.items.contains { $0.id == id } ? focused : nil
        case .sectionCode(section.id), .sectionTitle(section.id), .sectionNote(section.id), .lumpSum(section.id): focused
        default: nil
        }
    }

    /// La prima sezione opzionale, se prima ce ne sono di normali.
    private var firstOptional: String? {
        guard sections.first?.isOptional == false else { return nil }
        return sections.first(where: \.isOptional)?.id
    }

    private var optionalDivider: some View {
        HStack(spacing: 12) {
            Hairline()
            Text("Sezioni opzionali").font(.df(.footnote).weight(.medium)).foregroundStyle(.secondary).fixedSize()
            Hairline()
        }
        .padding(.vertical, 2)
    }

    private var addSectionButtons: some View {
        HStack(spacing: 10) {
            DashedButton(title: "Aggiungi sezione", tint: .secondary) { addSection(optional: false) }
            DashedButton(title: "Aggiungi sezione opzionale", tint: .purple) { addSection(optional: true) }
        }
    }

    private func addSection(optional: Bool) {
        withAnimation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion)) {
            let id = model.addSection(optional: optional)
            ui.pendingFocus = .sectionTitle(id)
        }
    }
}

/// Cosa può fare il menu «Preventivo» sulla finestra davanti.
struct EditorCommands {
    let model: QuoteEditorModel
    let formatter: RichFormatter
    let isTyping: Bool
    let isReadOnly: Bool
    let hasItem: Bool
    let hasSection: Bool
    let addItem: () -> Void
    let pastItems: () -> Void
    let duplicateItem: () -> Void
    let deleteItem: () -> Void
    let moveItem: (Int) -> Void
    let addSection: (Bool) -> Void
    let showPDF: () -> Void
    let show: (InspectorTab) -> Void
    let toggleInspector: () -> Void
}

/// Solo per dare un nome ai comandi di sistema `undo:` e `redo:`.
@objc private protocol EditorUndoActions {
    func undo(_ sender: Any?)
    func redo(_ sender: Any?)
}

extension FocusedValues {
    @Entry var editorCommands: EditorCommands?
}

struct EditorMenu: Commands {
    @FocusedValue(\.editorCommands) private var editor
    /// Nella pagina Comunicazioni il menu Formato e Annulla agiscono sulla lettera.
    @FocusedValue(\.letterFormatter) private var letter

    private func mark(_ mark: RichText.Marks) -> Binding<Bool> {
        if let letter {
            let key: WritableKeyPath<LetterDoc.Style, Bool> = mark == .bold ? \.bold : mark == .italic ? \.italic : mark == .underline ? \.underline : \.strike
            return Binding { letter.isActive && letter.style[keyPath: key] } set: { _ in letter.toggle(key) }
        }
        return Binding { editor?.formatter.isActive == true && editor?.formatter.marks.contains(mark) == true } set: { _ in editor?.formatter.toggle(mark) }
    }

    private func list(_ list: RichFormatter.List) -> Binding<Bool> {
        if let letter {
            let kind: LetterDoc.Kind = list == .bullet ? .bullet : .ordered
            return Binding { letter.isActive && letter.paragraph.kind == kind } set: { _ in letter.toggle(kind) }
        }
        return Binding { editor?.formatter.isActive == true && editor?.formatter.list == list } set: { _ in editor?.formatter.toggle(list) }
    }

    private func title(_ verb: String, _ name: String?) -> String {
        guard let name, !name.isEmpty else { return verb }
        return "\(verb) «\(name)»"
    }

    private func isOff(_ available: Bool?) -> Bool {
        guard let editor, let available else { return false }
        return editor.isTyping && !available
    }

    /// Nei campi che non sono del preventivo (ricerca, chat) vale l'Annulla del testo.
    private func act(_ system: Selector, _ change: (QuoteEditorModel) -> Void) {
        let inOtherField = NSApp.keyWindow?.firstResponder is NSText && editor?.isTyping != true
        if let editor, !inOtherField {
            withAnimation(Motion.smooth) { change(editor.model) }
        } else {
            NSApp.sendAction(system, to: nil, from: nil)
        }
    }

    var body: some Commands {
        CommandGroup(replacing: .undoRedo) {
            Button(title("Annulla", editor?.model.undoName)) { if let letter, letter.isActive { letter.undo() } else { act(#selector(EditorUndoActions.undo(_:))) { $0.undo() } } }
                .keyboardShortcut("z")
                .disabled(isOff(editor?.model.canUndo))
            Button(title("Ripristina", editor?.model.redoName)) { if let letter, letter.isActive { letter.redo() } else { act(#selector(EditorUndoActions.redo(_:))) { $0.redo() } } }
                .keyboardShortcut("z", modifiers: [.command, .shift])
                .disabled(isOff(editor?.model.canRedo))
        }
        CommandMenu("Formato") {
            let format = editor?.formatter
            let isOff = format?.isActive != true && letter?.isActive != true
            Group {
                Toggle("Grassetto", systemImage: "bold", isOn: mark(.bold)).keyboardShortcut("b")
                Toggle("Corsivo", systemImage: "italic", isOn: mark(.italic)).keyboardShortcut("i")
                Toggle("Sottolineato", systemImage: "underline", isOn: mark(.underline)).keyboardShortcut("u")
                Toggle("Barrato", systemImage: "strikethrough", isOn: mark(.strike)).keyboardShortcut("x", modifiers: [.command, .shift])
                Divider()
                Toggle("Elenco puntato", systemImage: "list.bullet", isOn: list(.bullet)).keyboardShortcut("8", modifiers: [.command, .shift])
                Toggle("Elenco numerato", systemImage: "list.number", isOn: list(.ordered)).keyboardShortcut("7", modifiers: [.command, .shift])
                Divider()
                Button("Rimuovi formattazione", systemImage: "eraser") {
                    if let letter { letter.clear() } else { format?.clear() }
                }
            }
            .disabled(isOff)
        }
        CommandMenu("Preventivo") {
            let canEdit = editor?.isReadOnly == false
            let onItem = canEdit && editor?.hasItem == true
            Button("Nuova voce", systemImage: "plus") { editor?.addItem() }
                .keyboardShortcut(.return)
                .disabled(!canEdit || editor?.hasSection != true)
            Button("Voce dai preventivi passati…", systemImage: "clock.arrow.circlepath") { editor?.pastItems() }
                .keyboardShortcut("l")
                .disabled(!canEdit || editor?.hasSection != true)
            Button("Duplica voce", systemImage: "plus.square.on.square") { editor?.duplicateItem() }
                .keyboardShortcut("d")
                .disabled(!onItem)
            Button("Sposta voce su", systemImage: "arrow.up") { editor?.moveItem(-1) }
                .keyboardShortcut(.upArrow, modifiers: [.command, .option])
                .disabled(!onItem)
            Button("Sposta voce giù", systemImage: "arrow.down") { editor?.moveItem(1) }
                .keyboardShortcut(.downArrow, modifiers: [.command, .option])
                .disabled(!onItem)
            Button("Elimina voce", systemImage: "trash") { editor?.deleteItem() }
                .keyboardShortcut(.delete, modifiers: [.command, .option])
                .disabled(!onItem)
            Divider()
            Button("Nuova sezione") { editor?.addSection(false) }
                .keyboardShortcut("n", modifiers: [.command, .shift])
                .disabled(!canEdit)
            Button("Nuova sezione opzionale") { editor?.addSection(true) }
                .disabled(!canEdit)
            Divider()
            Button("Anteprima PDF", systemImage: "eye") { editor?.showPDF() }
                .keyboardShortcut("e")
                .disabled(editor == nil)
            Divider()
            ForEach(Array(InspectorTab.available.enumerated()), id: \.element) { index, tab in
                Button(tab.title) { editor?.show(tab) }
                    .keyboardShortcut(KeyEquivalent(Character("\(index + 1)")), modifiers: [.command, .option])
                    .disabled(editor == nil)
            }
            Button("Mostra o nascondi il pannello") { editor?.toggleInspector() }
                .keyboardShortcut("0", modifiers: [.command, .option])
                .disabled(editor == nil)
        }
    }
}

// MARK: - Pezzi

/// Striscia d'avviso in vetro sotto la barra.
private struct NoticeBar<Message: View, Trailing: View>: View {
    let symbol: String
    let tint: Color?
    @ViewBuilder let message: Message
    @ViewBuilder let trailing: Trailing

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(tint ?? .secondary)
                .frame(width: 18)
            message
                .font(.df(.callout))
                .frame(maxWidth: .infinity, alignment: .leading)
            trailing
                .buttonStyle(.glass)
                .fixedSize()
        }
        .padding(.leading, 14)
        .padding(.trailing, 8)
        .padding(.vertical, 7)
        .glassEffect(tint.map { .regular.tint($0.opacity(0.16)) } ?? .regular, in: .rect(cornerRadius: 18))
    }
}

private struct ExtraChip: View {
    let extra: QuoteSummary
    let open: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: open) {
            HStack(spacing: 6) {
                Circle().fill(extra.status.color).frame(width: 7, height: 7)
                Text(extra.code.components(separatedBy: "-").last ?? extra.code)
                    .font(.system(size: 12.5, weight: .semibold, design: .monospaced))
                Text(Format.currency(extra.total)).font(.df(.footnote)).monospacedDigit().foregroundStyle(.secondary)
            }
            .padding(.horizontal, 10)
            .frame(height: 26)
            .background(Color.orange.opacity(hovering ? 0.24 : 0.14), in: .capsule)
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(extra.title)
    }
}

private struct DashedButton: View {
    let title: String
    let tint: Color
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: "plus")
                .font(.df(.callout).weight(.medium))
                .foregroundStyle(tint)
                .lineLimit(1)
                .frame(maxWidth: .infinity)
                .frame(height: 40)
                .background(tint.opacity(hovering ? 0.08 : 0), in: .capsule)
                .overlay {
                    Capsule()
                        .strokeBorder(tint.opacity(hovering ? 0.6 : 0.35), style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                }
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}

/// Firma del cliente: chiusa di partenza, come oggi.
private struct SignatureCard: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let signature: EditorSignature?
    @State private var isOpen = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion)) { isOpen.toggle() }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "signature").foregroundStyle(.secondary)
                    Text("Firma del cliente").font(.df(.headline))
                    Spacer()
                    Text(signature == nil ? "Nessuna firma" : "Firmato").font(.df(.callout)).foregroundStyle(.secondary)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                        .rotationEffect(.degrees(isOpen ? 180 : 0))
                        .frame(width: 26)
                }
                .padding(.leading, 14)
                .padding(.trailing, 8)
                .frame(height: 46)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            if isOpen {
                Hairline()
                Group {
                    if let signature {
                        Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 18, verticalSpacing: 7) {
                            GridRow { Text("Nome").foregroundStyle(.secondary); Text(signature.signerName) }
                            GridRow {
                                Text("Risposta").foregroundStyle(.secondary)
                                Text(signature.accepted ? "Accettato" : "Rifiutato").foregroundStyle(signature.accepted ? .green : .red)
                            }
                            GridRow { Text("Data").foregroundStyle(.secondary); Text(Format.date(signature.date)) }
                        }
                    } else {
                        Text("Il cliente firma dal link che gli mandi. Quando lo fa, qui trovi nome, data e firma.")
                            .foregroundStyle(.secondary)
                    }
                }
                .font(.df(.callout))
                .padding(14)
                .transition(.opacity)
            }
        }
        .background(Theme.cardFill)
        .clipShape(.rect(cornerRadius: Theme.cardRadius))
        .overlay(RoundedRectangle(cornerRadius: Theme.cardRadius).strokeBorder(Theme.hairline, lineWidth: 0.5))
    }
}

/// Condividi: link per il cliente con scadenza e PIN, come oggi.
private struct ShareButton: View {
    let model: QuoteEditorModel
    let say: (String) -> Void
    let writeEmail: () -> Void
    @State private var isOpen = false
    @State private var days = 30
    @State private var isWorking = false
    /// Il link appena creato: il PIN si vede solo adesso.
    @State private var new: QuoteEditorModel.PublicLink?
    private var isReadOnly: Bool { DataStore.shared.isReadOnly }

    private var quote: EditorQuote { model.head }
    private var isClosed: Bool { quote.status == .accepted || quote.status == .rejected }

    var body: some View {
        Button("Condividi", systemImage: "square.and.arrow.up") { isOpen = true }
            .help("Condividi con il cliente")
            .roundPopover(isPresented: $isOpen) {
                content
                    .font(.df(.callout))
                    .padding(16)
                    .frame(width: 320, alignment: .leading)
                    .onDisappear { new = nil }
            }
    }

    @ViewBuilder
    private var content: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Link per il cliente").font(.df(.headline))
            if isClosed {
                Text("Questo preventivo è già stato \(quote.status == .accepted ? "accettato" : "rifiutato") e non si può condividere di nuovo.")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else if quote.publicLinkActive {
                Label(quote.publicLinkExpiry.map { "Il link è attivo fino al \(Format.date($0))" } ?? "Il link è attivo", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                if let new { PINCard(pin: new.pin) }
                HStack {
                    Button("Copia link", systemImage: "link") {
                        run {
                            let address: String
                            if let new { address = new.url } else { address = try await model.linkAddress() }
                            ClientLinks.copy(address)
                            say("Link copiato")
                        }
                    }
                    Spacer()
                    Button("Revoca", role: .destructive) {
                        new = nil
                        withAnimation(Motion.smooth) { model.revokeLink() }
                    }
                    .disabled(isReadOnly)
                }
                .disabled(isWorking)
                .buttonStyle(.glass)
            } else {
                Stepper("Scade dopo \(days) giorni", value: $days, in: 5...365, step: 5).monospacedDigit()
                Text("Il cliente apre il preventivo con un PIN, che gli dici tu a voce.")
                    .font(.df(.footnote))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Genera link") {
                    run {
                        let link = try await model.createLink(days: days)
                        withAnimation(Motion.smooth) { new = link }
                    }
                }
                .buttonStyle(.glassProminent)
                .disabled(isWorking || isReadOnly)
            }
            Divider()
            Button("Invia per email…", systemImage: "envelope") {
                isOpen = false
                if DataStore.shared.isLive { writeEmail() } else { say("Nella dimostrazione le email non partono") }
            }
            .buttonStyle(.glass)
            .disabled(isReadOnly)
        }
    }

    private func run(_ work: @escaping @MainActor () async throws -> Void) {
        isWorking = true
        Task {
            await Account.reporting(work)
            isWorking = false
        }
    }
}
