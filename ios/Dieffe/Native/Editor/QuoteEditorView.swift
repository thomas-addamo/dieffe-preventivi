import SwiftUI

/// Editor nativo del preventivo: intestazione, sezioni con le loro voci,
/// totali e azioni (stato, PDF, link per il cliente, lavori extra, cestino).
struct QuoteEditorView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @State private var editor: QuoteEditorModel
    @State private var editingItem: String?
    @State private var editingSection: String?
    @State private var addingFromPast: String?
    @State private var showHeader = false
    @State private var showLink = false
    /// Cantiere collegato, aperto in un foglio sopra l'editor ("Fine" torna qui).
    @State private var siteSheet: LinkedSite?
    @State private var siteMessage: String?
    @State private var showEmail = false
    @State private var confirmTrash = false
    @State private var pendingDeleteSection: QuoteSection?
    @State private var working = false
    @State private var reordering = false
    @State private var orderingSections = false
    @State private var showSummary = false
    @State private var showChat = false
    @State private var showVoice = false
    @State private var keyboardVisible = false
    @State private var showSignature = false
    /// Inizio del sopralluogo in corso su questo preventivo (Dynamic Island).
    @State private var siteVisitStart: Date?
    /// Pannello «Sopralluogo»: annotazioni, foto e logistica di cantiere.
    @State private var showSurveyBoard = false

    init(quoteID: String) {
        _editor = State(initialValue: QuoteEditorModel(quoteID: quoteID))
    }

    var body: some View {
        NavigationStack {
            Group {
                if let quote = editor.quote {
                    content(quote)
                } else if let error = editor.loadError {
                    ContentUnavailableView {
                        Label("Impossibile aprire il preventivo", systemImage: "doc.questionmark")
                    } description: {
                        Text(error)
                    } actions: {
                        Button("Riprova") { Task { await editor.load() } }
                            .buttonStyle(.glassProminent)
                    }
                } else {
                    ProgressView().controlSize(.large)
                }
            }
            .toolbar { toolbar }
            .navigationBarTitleDisplayMode(.inline)
        }
        .task {
            editor.canEdit = model.canEdit
            editor.role = model.currentUser?.role ?? "viewer"
            await editor.load()
            if let quote = editor.quote {
                LiveActivities.startEditing(quote)
                siteVisitStart = LiveActivities.siteVisitStart(for: quote.id)
                if model.pendingAddItem == quote.id {
                    model.pendingAddItem = nil
                    await addItemFromIsland()
                }
            }
            #if DEBUG
            // -DieffeLiveDemo visit|task: sopralluogo o lavoro AI di prova (Dynamic Island).
            switch UserDefaults.standard.string(forKey: "DieffeLiveDemo") {
            case "visit": startSiteVisit()
            case "task":
                _ = try? await LiveActivities.track("Importazione", title: "Analizzo computo-metrico.pdf…", quote: editor.quote,
                                                    done: { (_: Void) in ("Pronto: 14 voci", "3 sezioni · Rifacimento bagno") }) {
                    try await Task.sleep(for: .seconds(12))
                }
            default: break
            }
            #endif
            switch PreviewOptions.editorSheet {
            case "summary": showSummary = true
            case "chat": showChat = true
            case "voice": showVoice = true
            case "survey": showSurveyBoard = true
            case "signature": showSignature = editor.quote?.signature != nil
            default: break
            }
        }
        .onChange(of: model.canEdit) { _, value in editor.canEdit = value }
        .onChange(of: editor.quote) { _, quote in
            if let quote { LiveActivities.updateEditing(quote) }
        }
        .onChange(of: scenePhase) { _, phase in
            // Il sopralluogo si può terminare anche dalla Dynamic Island.
            if phase == .active { siteVisitStart = LiveActivities.siteVisitStart(for: editor.quoteID) }
        }
        .onDisappear { LiveActivities.endEditing() }
        .sheet(item: Binding(get: { editingItem.map(IDBox.init) }, set: { editingItem = $0?.id })) { box in
            ItemEditView(editor: editor, itemID: box.id)
        }
        .sheet(item: Binding(get: { editingSection.map(IDBox.init) }, set: { editingSection = $0?.id })) { box in
            SectionEditView(editor: editor, sectionID: box.id)
        }
        .sheet(item: Binding(get: { addingFromPast.map(IDBox.init) }, set: { addingFromPast = $0?.id })) { box in
            PastItemPicker { picked in
                Task {
                    if let id = await editor.addItem(to: box.id, from: picked) { editingItem = id }
                }
            }
        }
        .sheet(isPresented: $showHeader) {
            HeaderEditView(editor: editor)
        }
        .sheet(isPresented: $showEmail) {
            SendEmailView(editor: editor)
        }
        .sheet(isPresented: $showLink) {
            PublicLinkView(editor: editor)
        }
        .sheet(item: $siteSheet) { site in
            NavigationStack {
                SiteRouteView(route: .site(site.id, tab: nil))
                    .navigationDestination(for: AltroRoute.self) { SiteRouteView(route: $0) }
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Fine", systemImage: "chevron.down") { siteSheet = nil }
                        }
                    }
            }
        }
        .alert("Nessun cantiere", isPresented: Binding(get: { siteMessage != nil }, set: { if !$0 { siteMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(siteMessage ?? "")
        }
        .sheet(isPresented: $orderingSections) {
            SectionsOrderView(editor: editor)
        }
        .sheet(isPresented: $showSummary) {
            TotalsSummaryView(editor: editor)
        }
        .sheet(isPresented: $showChat) {
            AIChatView(quote: editor.quote)
        }
        .sheet(isPresented: $showSurveyBoard) {
            SurveyBoardView(quoteID: editor.quoteID, isExtra: editor.quote?.isExtra ?? false)
        }
        .sheet(isPresented: $showVoice) {
            VoiceCommandView(editor: editor)
        }
        .sheet(isPresented: $showSignature) {
            if let signature = editor.quote?.signature {
                SignatureDetailView(editor: editor, signature: signature)
            }
        }
        .confirmationDialog("Spostare il preventivo nel cestino?", isPresented: $confirmTrash, titleVisibility: .visible) {
            Button("Sposta nel cestino", role: .destructive) { trash() }
        } message: {
            Text("Si può recuperare da Altro › Cestino.")
        }
        .confirmationDialog(
            "Eliminare la sezione \(pendingDeleteSection?.code ?? "")?",
            isPresented: Binding(get: { pendingDeleteSection != nil }, set: { if !$0 { pendingDeleteSection = nil } }),
            titleVisibility: .visible,
            presenting: pendingDeleteSection
        ) { section in
            Button("Elimina sezione e voci", role: .destructive) { Task { await editor.deleteSection(section.id) } }
        } message: { section in
            Text(section.items.isEmpty ? "La sezione è vuota." : "Verranno eliminate anche \(Format.count(section.items.count, "voce", "voci")).")
        }
    }

    // MARK: Contenuto

    private func content(_ quote: QuoteDetail) -> some View {
        let totals = quote.totals
        return List {
            banners(quote)

            Section {
                Button { showHeader = true } label: {
                    HeaderSummary(quote: quote)
                }
                .tint(.primary)
            }

            SignatureSection(quote: quote) { showSignature = true }

            ForEach(quote.sections) { section in
                sectionView(section)
            }

            if editor.isEditable {
                Section {
                    Button("Aggiungi sezione", systemImage: "rectangle.stack.badge.plus") {
                        Task { _ = await editor.addSection(optional: false) }
                    }
                    Button("Aggiungi sezione opzionale", systemImage: "rectangle.dashed.badge.record") {
                        Task { _ = await editor.addSection(optional: true) }
                    }
                }
            }

            TotalsSection(editor: editor, quote: quote, totals: totals)
        }
        .listStyle(.insetGrouped)
        // Meno vuoto in alto e tra le sezioni: prima sembravano spazi messi a caso.
        .contentMargins(.top, 4, for: .scrollContent)
        .listSectionSpacing(16)
        .environment(\.editMode, .constant(reordering ? .active : .inactive))
        .refreshable { await editor.flush(); await editor.load() }
        .safeAreaInset(edge: .bottom) {
            HStack(spacing: 10) {
                TotalBar(total: totals.total, taxable: totals.taxable, state: editor.saveState) { showSummary = true }
                if editor.canEdit {
                    // Un solo tasto IA: si sceglie se parlare (comando vocale, D1c,
                    // solo se il preventivo è modificabile) o scrivere all'assistente.
                    Menu {
                        if editor.isEditable {
                            Button("Modifica a voce", systemImage: "waveform") { showVoice = true }
                        }
                        Button("Scrivi all'assistente", systemImage: "bubble.left.and.text.bubble.right") { showChat = true }
                    } label: {
                        Image(systemName: "sparkles")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 50, height: 50)
                            .contentShape(Circle())
                    }
                    .menuOrder(.fixed)
                    .glassEffect(.regular.tint(.purple).interactive(), in: Circle())
                    .accessibilityLabel("Assistente AI")
                }
            }
            .padding(.horizontal, 16)
            // Alla stessa altezza della tab bar di sistema: scende nella zona
            // dell'indicatore Home (non con la tastiera aperta).
            .padding(.bottom, keyboardVisible ? 6 : -11)
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in keyboardVisible = true }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in keyboardVisible = false }
        .navigationTitle(quote.code)
    }

    @ViewBuilder
    private func banners(_ quote: QuoteDetail) -> some View {
        if let start = siteVisitStart {
            Section {
                HStack(spacing: 12) {
                    Image(systemName: "mappin.and.ellipse")
                        .font(.title3)
                        .foregroundStyle(.tint)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Sopralluogo in corso").font(.df(.subheadline).weight(.semibold))
                        Text(timerInterval: start...Date.distantFuture, countsDown: false)
                            .font(.df(.caption).monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Termina") { endSiteVisit() }
                        .buttonStyle(.glass)
                }
            } footer: { SwiftUI.Group {
                Text("Lo trovi anche nella Dynamic Island e sulla schermata di blocco.")
            }.font(.df(.footnote)) }
        }
        if let lock = quote.lock, lock.locked, editor.canEdit {
            // Blocco (B1): perché è in sola lettura e cosa si può fare.
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    Label(lock.title ?? "Preventivo bloccato", systemImage: "lock.fill")
                        .font(.df(.subheadline).weight(.semibold))
                        .foregroundStyle(.orange)
                    if let message = lock.message {
                        Text(message).font(.df(.subheadline)).foregroundStyle(.secondary)
                    }
                    if lock.requestedAt != nil {
                        Label(editor.role == "admin" ? "C'è una richiesta di sblocco in attesa." : "Richiesta di sblocco inviata all'amministratore.",
                              systemImage: "clock")
                            .font(.df(.footnote).weight(.medium))
                    }
                    HStack(spacing: 10) {
                        if lock.canUnlock {
                            Button {
                                Task { await editor.setLocked(false) }
                            } label: {
                                // Icona e testo espliciti: con Label lo stile "glass" non mostrava il lucchetto.
                                HStack(spacing: 6) {
                                    Image(systemName: "lock.open.fill")
                                    Text(lock.requestedAt != nil && editor.role == "admin" ? "Approva e sblocca" : "Sblocca")
                                }
                                .foregroundStyle(.white)
                            }
                            .buttonStyle(.glassProminent)
                        }
                        if lock.requestedAt != nil, editor.role == "admin" || lock.canRequest {
                            Button(editor.role == "admin" ? "Rifiuta" : "Ritira richiesta") {
                                Task { await editor.cancelUnlockRequest() }
                            }
                            .buttonStyle(.glass)
                        } else if lock.canRequest {
                            Button {
                                Task { _ = await editor.requestUnlock() }
                            } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: "paperplane.fill")
                                    Text("Richiedi sblocco")
                                }
                                .foregroundStyle(.white)
                            }
                            .buttonStyle(.glassProminent)
                        }
                    }
                    .font(.df(.subheadline).weight(.semibold))
                }
                .padding(.vertical, 4)
            }
        } else if quote.lock == nil, quote.isLocked {
            Section {
                Label(editor.role == "admin"
                      ? "Preventivo bloccato: solo gli amministratori possono modificarlo."
                      : "Preventivo bloccato dall'amministratore: puoi solo consultarlo.",
                      systemImage: "lock.fill")
                    .font(.df(.subheadline))
                    .foregroundStyle(.orange)
            }
        } else if !editor.canEdit {
            Section {
                Label("Il tuo profilo può consultare i preventivi ma non modificarli.", systemImage: "eye")
                    .font(.df(.subheadline))
                    .foregroundStyle(.secondary)
            }
        }
        if quote.isExtra || !editor.extras.isEmpty {
            Section {
                if quote.isExtra, let parent = quote.parentQuoteId {
                    Button {
                        open(parent)
                    } label: {
                        Label("Lavoro extra del preventivo principale", systemImage: "arrow.turn.left.up")
                    }
                }
                ForEach(editor.extras.filter { $0.id != quote.id }) { extra in
                    Button { open(extra.id) } label: {
                        HStack {
                            Label {
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(extra.code).font(.caption.monospaced().weight(.semibold))
                                    Text(extra.title).font(.df(.subheadline)).foregroundStyle(Color.primary).lineLimit(1)
                                }
                            } icon: {
                                Image(systemName: "doc.badge.plus").foregroundStyle(.orange)
                            }
                            Spacer()
                            StatusBadge(status: extra.status)
                        }
                    }
                }
            } header: { SwiftUI.Group {
                Text("Lavori extra")
            }.font(.df(.headline)) }
        }
    }

    private func sectionView(_ section: QuoteSection) -> some View {
        Section {
            if let description = section.description.nonEmpty {
                Text(description)
                    .font(.df(.footnote))
                    .foregroundStyle(.secondary)
            }
            if section.isOptional {
                Toggle("Inclusa nel totale", isOn: Binding(
                    get: { section.isOptionalIncluded },
                    set: { value in editor.updateSection(section.id) { $0.isOptionalIncluded = value } }
                ))
                .disabled(!editor.isEditable)
            }
            ForEach(section.items) { item in
                Button { editingItem = item.id } label: {
                    ItemRow(item: item, lumpSum: section.lumpSum)
                }
                .tint(.primary)
                .swipeActions(edge: .trailing) {
                    if editor.isEditable {
                        Button("Elimina", systemImage: "trash", role: .destructive) {
                            Task { await editor.deleteItem(item.id) }
                        }
                        Button("Duplica", systemImage: "plus.square.on.square") {
                            Task { await editor.duplicateItem(item.id) }
                        }
                        .tint(.indigo)
                    }
                }
                .contextMenu {
                    if editor.isEditable {
                        Button("Modifica", systemImage: "pencil") { editingItem = item.id }
                        Button("Duplica", systemImage: "plus.square.on.square") { Task { await editor.duplicateItem(item.id) } }
                        DestructiveButton("Elimina", systemImage: "trash") { Task { await editor.deleteItem(item.id) } }
                    }
                }
            }
            .onMove(perform: editor.isEditable ? { editor.moveItems(in: section.id, from: $0, to: $1) } : nil)

            if editor.isEditable {
                HStack {
                    Button("Voce", systemImage: "plus.circle.fill") {
                        Task { if let id = await editor.addItem(to: section.id) { editingItem = id } }
                    }
                    Spacer()
                    Button("Dai preventivi passati", systemImage: "clock.arrow.circlepath") { addingFromPast = section.id }
                }
                .buttonStyle(.borderless)
                .font(.df(.subheadline).weight(.medium))
            }
            if let note = section.sectionNote.nonEmpty {
                Label(note, systemImage: "note.text")
                    .font(.df(.footnote))
                    .foregroundStyle(.secondary)
            }
        } header: { SwiftUI.Group {
            SectionHeader(section: section, editable: editor.isEditable,
                          edit: { editingSection = section.id },
                          delete: { pendingDeleteSection = section })
        }.font(.df(.headline)) }
    }

    // MARK: Barra

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button("Chiudi", systemImage: "chevron.down") { close() }
        }
        // Codice e titolo a sinistra, accanto alla freccia: al centro un codice
        // corto e un titolo lungo non restavano allineati (Thomas, 2026-12-12).
        if let quote = editor.quote {
            ToolbarItem(placement: .topBarLeading) {
                DieffeBarTitle(title: quote.code, subtitle: quote.title, alignment: .leading)
                    .frame(width: max(120, UIScreen.main.bounds.width - 250), alignment: .leading)
            }
            .sharedBackgroundVisibility(.hidden)
        }
        // Vuoto: nasconde il titolo di sistema al centro.
        ToolbarItem(placement: .principal) { Color.clear.frame(width: 1, height: 1) }
        if reordering {
            ToolbarItem(placement: .confirmationAction) {
                Button("Fine", systemImage: "checkmark") { withAnimation { reordering = false } }
            }
        } else if let quote = editor.quote {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Picker("Stato", selection: Binding(
                        get: { quote.status },
                        set: { status in Task { await editor.setStatus(status) } }
                    )) {
                        ForEach(QuoteStatus.allCases) { Label($0.label, systemImage: $0.symbol).tag($0) }
                    }
                } label: {
                    StatusBadge(status: quote.status)
                }
                .disabled(!editor.canChangeStatus)
            }
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button("Sopralluogo: note, foto e logistica", systemImage: "list.clipboard") { showSurveyBoard = true }
                    if model.sitesEnabled {
                        Button("Vai al cantiere", systemImage: "hammer") { goToSite(status: quote.status) }
                    }
                    Section("Condividi") {
                        if editor.canEdit {
                            Button("Invia per email", systemImage: "envelope") { showEmail = true }
                        }
                        Button("PDF", systemImage: "doc.richtext") { export("pdf") }
                        Button("Link per il cliente", systemImage: "link") { showLink = true }
                            .disabled(!editor.canEdit && !quote.publicLinkActive)
                        Button("Excel", systemImage: "tablecells") { export("excel") }
                        Button("CSV", systemImage: "doc.plaintext") { export("csv") }
                    }
                    if editor.canEdit {
                        Section {
                            if editor.isEditable {
                                Button("Riordina le voci", systemImage: "arrow.up.arrow.down") {
                                    withAnimation { reordering = true }
                                }
                                if quote.sections.count > 1 {
                                    Button("Ordine delle sezioni", systemImage: "list.number") { orderingSections = true }
                                }
                            }
                            if !quote.isExtra {
                                Button("Nuovo lavoro extra", systemImage: "doc.badge.plus") { createExtra() }
                            }
                            if siteVisitStart == nil {
                                Button("Inizia sopralluogo", systemImage: "mappin.and.ellipse") { startSiteVisit() }
                            } else {
                                Button("Termina sopralluogo", systemImage: "stop.circle") { endSiteVisit() }
                            }
                            if let lock = quote.lock {
                                if lock.locked, lock.canUnlock {
                                    Button("Sblocca modifiche", systemImage: "lock.open") { Task { await editor.setLocked(false) } }
                                } else if !lock.locked, lock.canRelock == true {
                                    Button("Riblocca", systemImage: "lock") { Task { await editor.setLocked(true) } }
                                } else if !lock.locked, editor.role == "admin" {
                                    Button("Blocca modifiche", systemImage: "lock") { Task { await editor.setLocked(true) } }
                                }
                            } else if editor.role == "admin" {
                                Button(quote.isLocked ? "Sblocca modifiche" : "Blocca modifiche",
                                       systemImage: quote.isLocked ? "lock.open" : "lock") {
                                    Task { await editor.setLocked(!quote.isLocked) }
                                }
                            }
                        }
                    }
                    Section {
                        Button("Apri nel sito", systemImage: "safari") { openWeb() }
                        if editor.isEditable {
                            DestructiveButton("Sposta nel cestino", systemImage: "trash") { confirmTrash = true }
                        }
                    }
                } label: {
                    if working { ProgressView() } else { Label("Azioni", systemImage: "ellipsis") }
                }
            }
        }
    }

    // MARK: Azioni

    // MARK: Sopralluogo e Dynamic Island

    private func startSiteVisit() {
        guard let quote = editor.quote else { return }
        if LiveActivities.startSiteVisit(quote) {
            withAnimation { siteVisitStart = LiveActivities.siteVisitStart(for: quote.id) }
        } else if !LiveActivities.isAvailable {
            model.lastError = "Attiva le Attività in tempo reale per Dieffe in Impostazioni › Dieffe."
        }
    }

    private func endSiteVisit() {
        Task {
            await LiveActivities.endSiteVisit(editor.quoteID)
            withAnimation { siteVisitStart = nil }
            if let quote = editor.quote { LiveActivities.startEditing(quote) }
        }
    }

    /// "Aggiungi voce" dal sopralluogo: nuova voce nell'ultima sezione.
    private func addItemFromIsland() async {
        guard editor.isEditable, let quote = editor.quote else { return }
        var sectionID = quote.sections.last?.id
        if sectionID == nil { sectionID = await editor.addSection(optional: false) }
        if let sectionID, let id = await editor.addItem(to: sectionID) { editingItem = id }
    }

    private func close() {
        Task {
            await editor.flush()
            model.closeEditor()
        }
    }

    private func open(_ id: String) {
        Task {
            await editor.flush()
            model.openQuote(id)
        }
    }

    /// Apre il cantiere del preventivo; se non c'è ancora spiega come nasce.
    /// Il server lo crea subito se il preventivo è inviato o accettato.
    private func goToSite(status: QuoteStatus) {
        working = true
        Task {
            defer { working = false }
            await editor.flush()
            do {
                let response: LinkedSiteResponse = try await APIClient.shared.get("/api/quotes/\(editor.quoteID)/site")
                if let site = response.site {
                    siteSheet = site
                } else {
                    siteMessage = status == .draft
                        ? "Il cantiere si crea da solo quando il preventivo viene inviato al cliente (stato «Inviato») e parte quando è «Accettato»."
                        : "Il preventivo non è più inviato né accettato: il cantiere torna disponibile se rimetti lo stato su «Inviato» o «Accettato»."
                }
            } catch {
                model.lastError = error.localizedDescription
            }
        }
    }

    private func openWeb() {
        Task {
            await editor.flush()
            model.openWebEditor(editor.quoteID)
        }
    }

    private func export(_ format: String) {
        working = true
        Task {
            defer { working = false }
            if let url = await editor.exportFile(format) { model.previewURL = url }
        }
    }

    private func createExtra() {
        working = true
        Task {
            defer { working = false }
            if let id = await editor.createExtra() {
                model.dataChanged()
                model.openQuote(id)
            }
        }
    }

    private func trash() {
        Task {
            if await editor.trash() {
                model.closeEditor()
            }
        }
    }
}

/// Ordine delle sezioni, trascinando le maniglie.
private struct SectionsOrderView: View {
    let editor: QuoteEditorModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                ForEach(editor.quote?.sections ?? []) { section in
                    HStack(spacing: 10) {
                        Text(section.code)
                            .font(.df(.caption).weight(.bold))
                            .foregroundStyle(.secondary)
                        Text(section.title)
                        Spacer()
                        Text(Format.currency(section.total))
                            .font(.df(.subheadline))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                }
                .onMove { editor.moveSections(from: $0, to: $1) }
            }
            .environment(\.editMode, .constant(.active))
            .dieffeInlineTitle("Ordine delle sezioni")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fine", systemImage: "checkmark") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

struct IDBox: Identifiable {
    let id: String
}

// MARK: - Parti

private struct HeaderSummary: View {
    let quote: QuoteDetail

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(quote.title)
                .font(.df(.title3).weight(.bold))
                .multilineTextAlignment(.leading)
            VStack(alignment: .leading, spacing: 6) {
                detail("person", quote.client?.name ?? "Nessun cliente")
                if let address = quote.projectAddress.nonEmpty { detail("mappin.and.ellipse", address) }
                detail("percent", "IVA \(quote.vatRate.formatted())%")
                if let valid = quote.validUntil.nonEmpty { detail("calendar", "Valido fino al \(Format.date(valid))") }
            }
            .font(.df(.subheadline))
            .foregroundStyle(.secondary)
            Text("Modifica intestazione")
                .font(.df(.footnote).weight(.semibold))
                .foregroundStyle(Color.accentColor)
        }
        .padding(.vertical, 4)
    }

    private func detail(_ symbol: String, _ text: String) -> some View {
        Label(text, systemImage: symbol)
            .labelStyle(.titleAndIcon)
            .lineLimit(2)
    }
}

private struct SectionHeader: View {
    let section: QuoteSection
    let editable: Bool
    let edit: () -> Void
    let delete: () -> Void

    private var tags: String? {
        let list = [section.isOptional ? "Opzionale" : nil, section.lumpSum ? "A corpo" : nil].compactMap { $0 }
        return list.isEmpty ? nil : list.joined(separator: " · ")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // Titolo su tutta la riga: prima divideva lo spazio con il totale
            // e andava a capo in tre righe.
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(section.code)
                    .font(.df(.footnote).weight(.bold))
                    .foregroundStyle(.white)
                    .frame(minWidth: 22)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(section.isOptional ? Color.orange : Color.accentColor,
                                in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                    .alignmentGuide(.firstTextBaseline) { $0[.firstTextBaseline] }
                Text(section.title)
                    .font(.df(.headline))
                    .foregroundStyle(Color.primary)
                    .textCase(nil)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                if editable {
                    Menu {
                        Button("Modifica sezione", systemImage: "pencil", action: edit)
                        DestructiveButton("Elimina sezione", systemImage: "trash", action: delete)
                    } label: {
                        Image(systemName: "ellipsis.circle")
                            .font(.body)
                    }
                }
            }
            HStack(alignment: .firstTextBaseline) {
                if let tags {
                    Text(tags)
                        .font(.df(.footnote))
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                Text(Format.currency(section.total))
                    .font(.df(.headline))
                    .monospacedDigit()
                    .foregroundStyle(Color.primary)
                    .lineLimit(1)
            }
            .textCase(nil)
        }
    }
}

private struct ItemRow: View {
    let item: QuoteItem
    let lumpSum: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if item.description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text("Voce senza descrizione")
                    .font(.df(.body))
                    .italic()
                    .foregroundStyle(.secondary)
            } else {
                Text(RichText.attributed(item.description))
                    .font(.df(.body))
                    .lineLimit(4)
                    .multilineTextAlignment(.leading)
            }
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(item.quantity.formatted(.number.locale(Locale(identifier: "it_IT")))) \(item.unitOfMeasure) × \(Format.currency(item.unitPrice))")
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                    if item.discount > 0 || !item.images.isEmpty {
                        HStack(spacing: 10) {
                            if item.discount > 0 {
                                Text("Sconto \(item.discount.formatted())%")
                                    .foregroundStyle(.green)
                            }
                            if !item.images.isEmpty {
                                Label("\(item.images.count)", systemImage: "photo")
                                    .labelStyle(.titleAndIcon)
                            }
                        }
                        .font(.df(.footnote))
                    }
                }
                .font(.df(.subheadline))
                .foregroundStyle(.secondary)
                Spacer(minLength: 8)
                Text(Format.currency(item.total))
                    .font(.df(.headline).weight(.bold))
                    .foregroundStyle(lumpSum ? .secondary : .primary)
                    .strikethrough(lumpSum)
                    .lineLimit(1)
                    .fixedSize()
            }
            .monospacedDigit()
        }
        .padding(.vertical, 4)
    }
}

private struct TotalsSection: View {
    let editor: QuoteEditorModel
    let quote: QuoteDetail
    let totals: QuoteTotals

    var body: some View {
        Section("Riepilogo") {
            row("Subtotale lavori", totals.baseSubtotal)
            if totals.optionalIncluded > 0 { row("Opzionali inclusi", totals.optionalIncluded) }
            Picker("Sconto", selection: Binding(
                get: { quote.discountType },
                set: { type in editor.updateHeader { $0.discountType = type; if type == nil { $0.discountValue = nil } } }
            )) {
                Text("Nessuno").tag(DiscountType?.none)
                ForEach(DiscountType.allCases) { Text($0.label).tag(Optional($0)) }
            }
            .disabled(!editor.isEditable)
            if let type = quote.discountType {
                LabeledContent(type == .percent ? "Sconto %" : "Sconto €") {
                    DecimalField(placeholder: "0", value: Binding(
                        get: { quote.discountValue ?? 0 },
                        set: { value in editor.updateHeader { $0.discountValue = max(0, value) } }
                    ), suffix: quote.discountType == .percent ? "%" : "€")
                    .multilineTextAlignment(.trailing)
                    .disabled(!editor.isEditable)
                }
                row("Sconto", -totals.discountAmount)
            }
            row("Imponibile", totals.taxable, bold: true)
            Picker("IVA", selection: Binding(
                get: { quote.vatRate },
                set: { rate in editor.updateHeader { $0.vatRate = rate } }
            )) {
                ForEach(QuoteOptions.vatRates, id: \.0) { Text($0.1).tag($0.0) }
            }
            .disabled(!editor.isEditable)
            row("IVA \(quote.vatRate.formatted())%", totals.vat)
            row("Totale", totals.total, bold: true)
        }
    }

    private func row(_ label: String, _ value: Double, bold: Bool = false) -> some View {
        LabeledContent(label) {
            Text(Format.currency(value))
                .monospacedDigit()
                .fontWeight(bold ? .bold : .regular)
                .foregroundStyle(Color.primary)
        }
        .fontWeight(bold ? .semibold : .regular)
    }
}

/// Totale sempre visibile in basso, con lo stato del salvataggio.
private struct TotalBar: View {
    let total: Double
    let taxable: Double
    let state: QuoteEditorModel.SaveState
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 4) {
                        Text("Totale IVA inclusa")
                        Image(systemName: "chevron.up").fontWeight(.bold)
                    }
                    .lineLimit(1)
                    .font(.df(.caption2))
                    .foregroundStyle(.secondary)
                    Text(Format.currency(total))
                        .font(.df(.headline).weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(Color.primary)
                        .contentTransition(.numericText())
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .layoutPriority(1)
                Spacer(minLength: 8)
                saveLabel
                    .font(.df(.caption).weight(.medium))
            }
            .padding(.horizontal, 18)
            .frame(height: 50)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: Capsule())
        .animation(.default, value: total)
        .accessibilityHint("Apre il riepilogo dei totali")
    }

    @ViewBuilder
    private var saveLabel: some View {
        switch state {
        case .saved:
            Label("Salvato", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
        case .pending:
            Label("Modificato", systemImage: "pencil.circle").foregroundStyle(.secondary)
        case .saving:
            HStack(spacing: 6) { ProgressView().controlSize(.small); Text("Salvataggio…") }
                .foregroundStyle(.secondary)
        case .failed(let message):
            Label(message, systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(.red)
                .lineLimit(2)
                .frame(maxWidth: 170, alignment: .trailing)
        }
    }
}

/// Cantiere collegato a un preventivo (GET /api/quotes/:id/site).
struct LinkedSite: Decodable, Identifiable {
    let id: String
    let name: String
    let status: String?
    let archivedAt: String?
}

struct LinkedSiteResponse: Decodable {
    let site: LinkedSite?
}

