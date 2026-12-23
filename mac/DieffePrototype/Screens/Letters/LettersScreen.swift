import SwiftUI
import UniformTypeIdentifiers

/// La pagina Comunicazioni (PROGETTO.md §7.9), disposta come oggi: a sinistra
/// destinatari, oggetto e foglio; a destra il documento (luogo, data, firma, timbro).
///
///     COM-2026-003  Salvata                                    (Archivio 3) (＋ Nuova)
///     Destinatari                       (Aggiungi ⌄)       Documento
///     ┌ (Condòmini ⌄)                              × ┐     Luogo     [Torino        ]
///     └ [Gent.mi Condòmini] [Condominio Le Querce]   ┘     Data      [22/12/2026    ]
///     Oggetto [Avviso inizio lavori in facciata      ]     Firmatario[Il titolare   ]
///     ( ↶ ↷ | Testo ⌄ Helvetica ⌄ − 11 + | B I U S … )     Timbro Dieffe          (●)
///     ┌ foglio bianco ───────────────────────────────┐     (        Salva          )
///     │ Gentili Condòmini, …                         │     (Anteprima) (   PDF     )
struct LettersScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var formatter = LetterFormatter()
    @State private var preview: LetterRecord?
    @State private var sheetHeight: CGFloat = 0
    @State private var position = ScrollPosition(edge: .top)

    private var smooth: Animation { Motion.resolve(Motion.smooth, reduceMotion: reduceMotion) }

    var body: some View {
        @Bindable var desk = model.letters
        // Uno scorrimento solo per le due colonne: la barra in alto sfuma come nelle altre pagine.
        ScrollView {
            HStack(alignment: .top, spacing: 28) {
                VStack(alignment: .leading, spacing: 22) {
                    recipients
                    SheetField(title: "Oggetto", text: $desk.draft.subject, prompt: "Es: Avviso inizio lavori in facciata")
                        .fontWeight(.medium)
                    letter
                }
                .frame(maxWidth: 860)
                LetterDocumentPanel(desk: desk, preview: { Task { preview = await desk.save() } },
                                    export: { Task { if let record = await desk.save() { await LetterExport.save(record, desk) } } })
                    .frame(width: 300)
                    // Resta ferma mentre la lettera scorre; se la finestra è bassa si ferma quando se ne vede il fondo.
                    .visualEffect { content, box in
                        let height = box.bounds(of: .scrollView(axis: .vertical))?.height ?? .infinity
                        let stop = min(10, height - box.size.height - 24)
                        return content.offset(y: max(0, stop - box.frame(in: .scrollView(axis: .vertical)).minY))
                    }
            }
            .padding(.horizontal, Theme.pageMargin)
            .padding(.top, 10)
            .padding(.bottom, 40)
            .frame(maxWidth: .infinity)
            .pageEntrance()
        }
        .scrollPosition($position)
        .onChange(of: desk.opened) { position.scrollTo(edge: .top) }
        .scrollEdgeEffectStyle(.soft, for: .top)
        .safeAreaBar(edge: .top) {
            bar.padding(.horizontal, Theme.pageMargin).padding(.vertical, 10)
        }
        .toast($desk.message)
        .sheet(isPresented: $desk.showArchive) { LetterArchive(desk: desk) }
        .sheet(item: $preview) { PDFPreviewSheet(letter: $0) }
        .modifier(DiscardAlert(desk: desk, isHere: !desk.showArchive))
        .focusedSceneValue(\.letterFormatter, formatter)
    }

    // MARK: Barra

    private var bar: some View {
        let desk = model.letters
        return HStack(spacing: 10) {
            Text(desk.current?.code ?? "Nuova comunicazione")
                .font(desk.current == nil ? .df(.headline) : .system(size: 14, weight: .semibold, design: .monospaced))
                .foregroundStyle(desk.current == nil ? Color.primary : .accentColor)
                .contentTransition(.opacity)
            Text(status.text)
                .font(.df(.callout))
                .foregroundStyle(status.isWarning ? Theme.extraInk : .secondary)
                .contentTransition(.opacity)
            Spacer(minLength: 8)
            HStack(spacing: 8) {
                Button { desk.showArchive = true } label: {
                    HStack(spacing: 6) {
                        Label("Archivio", systemImage: "archivebox")
                        if !model.store.letters.isEmpty {
                            Text("\(model.store.letters.count)").monospacedDigit().foregroundStyle(.secondary)
                                .contentTransition(.numericText(value: Double(model.store.letters.count)))
                        }
                    }
                }
                .buttonStyle(.glass)
                .help("Le comunicazioni salvate")
                Button("Nuova", systemImage: "plus") { desk.start { desk in withAnimation(smooth) { desk.reset() } } }
                    .buttonStyle(.glassProminent)
                    .help("Nuova comunicazione (⌥⌘N)")
            }
            .barControls()
            .fixedSize()
        }
        .lineLimit(1)
        .animation(smooth, value: desk.isDirty)
        .animation(smooth, value: desk.current?.id)
    }

    private var status: (text: String, isWarning: Bool) {
        let desk = model.letters
        if desk.current == nil { return (desk.isDirty ? "Non ancora salvata" : "", false) }
        return desk.isDirty ? ("Modifiche non salvate", true) : ("Salvata", false)
    }

    // MARK: Destinatari

    private var recipients: some View {
        @Bindable var desk = model.letters
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Destinatari").font(.df(.headline)).accessibilityAddTraits(.isHeader)
                Spacer()
                Menu {
                    ForEach(RecipientKind.allCases) { kind in
                        Button(kind.label) { withAnimation(smooth) { desk.draft.recipients.append(LetterRecipient(kind)) } }
                    }
                } label: {
                    Label("Aggiungi", systemImage: "plus").labelStyle(.titleAndIcon)
                }
                .menuStyle(.button)
                .buttonStyle(.glass)
                .barControls()
                .fixedSize()
                .disabled(desk.draft.recipients.count >= 20)
                .help("Aggiungi un destinatario")
            }
            if desk.draft.recipients.isEmpty {
                Text("Nessun destinatario. Aggiungi il cliente, i condòmini, l'architetto o chi preferisci.")
                    .font(.df(.callout))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(18)
                    .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.primary.opacity(0.18), style: StrokeStyle(lineWidth: 1, dash: [5, 4])))
                    .transition(.opacity)
            }
            ForEach(desk.draft.recipients) { recipient in
                RecipientCard(recipient: binding(recipient)) {
                    let id = recipient.id
                    withAnimation(smooth) { desk.draft.recipients.removeAll { $0.id == id } }
                }
                .transition(.opacity.combined(with: .scale(scale: 0.98, anchor: .top)))
            }
        }
    }

    /// Cerca il destinatario ogni volta: mentre la scheda tolta svanisce, i suoi campi leggono ancora l'ultimo valore.
    private func binding(_ recipient: LetterRecipient) -> Binding<LetterRecipient> {
        let desk = model.letters
        return Binding {
            desk.draft.recipients.first { $0.id == recipient.id } ?? recipient
        } set: { new in
            guard let index = desk.draft.recipients.firstIndex(where: { $0.id == recipient.id }) else { return }
            desk.draft.recipients[index] = new
        }
    }

    // MARK: Foglio

    private var letter: some View {
        @Bindable var desk = model.letters
        return VStack(alignment: .leading, spacing: 10) {
            LetterToolbar(formatter: formatter)
                // Scorrendo una lettera lunga, la barra resta in cima al foglio.
                .visualEffect { [sheetHeight] content, box in
                    let hidden = -box.frame(in: .scrollView(axis: .vertical)).minY + 8
                    return content.offset(y: min(max(hidden, 0), max(sheetHeight - 60, 0)))
                }
                .zIndex(1)
            LetterField(doc: $desk.draft.body, formatter: formatter)
                .overlay(alignment: .topLeading) {
                    if desk.draft.body.isEmpty, desk.draft.body.blocks.count == 1, desk.draft.body.blocks[0].paragraph.kind == .text {
                        Text("Scrivi qui il testo della comunicazione…")
                            .font(.custom("Helvetica", fixedSize: 11 * LetterText.screen))
                            .foregroundStyle(Color(hex: 0x9CA3AF))
                            .padding(.top, 3)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                }
                .padding(.horizontal, 44)
                .padding(.vertical, 40)
                .background {
                    RoundedRectangle(cornerRadius: Theme.cardRadius).fill(.white)
                        .contentShape(.rect)
                        .onTapGesture { formatter.focus() }
                }
                .overlay(RoundedRectangle(cornerRadius: Theme.cardRadius).strokeBorder(Theme.hairline, lineWidth: 0.5))
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { sheetHeight = $0 }
        }
    }
}

// MARK: - Destinatario

private struct RecipientCard: View {
    @Environment(AppModel.self) private var model
    @Binding var recipient: LetterRecipient
    let remove: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Menu {
                    Picker("Tipo", selection: Binding { recipient.kind } set: { recipient.change(to: $0) }) {
                        ForEach(RecipientKind.allCases) { Text($0.label).tag($0) }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                } label: {
                    Text(recipient.kind.label)
                }
                .menuStyle(.button)
                .buttonStyle(.glass)
                .fixedSize()
                if recipient.kind == .cliente, !model.store.clients.isEmpty {
                    ClientChoice(name: recipient.name) { client in
                        recipient.clientID = client.id
                        recipient.name = client.name
                        recipient.address = client.address ?? ""
                        recipient.email = client.email ?? ""
                    }
                }
                Spacer(minLength: 0)
                Button("Togli il destinatario", systemImage: "xmark", action: remove)
                    .buttonStyle(RowIconButtonStyle())
                    .help("Togli il destinatario")
            }
            .barControls()
            HStack(alignment: .top, spacing: 12) {
                SheetField(title: "Formula", text: $recipient.salutation, prompt: "Spett.le").frame(width: 200)
                SheetField(title: "Nome", text: $recipient.name, prompt: recipient.kind.namePrompt)
            }
            HStack(alignment: .top, spacing: 12) {
                SheetField(title: "Indirizzo", text: $recipient.address, prompt: "Anche su più righe", lines: 1...4)
                SheetField(title: "Email (facoltativa)", text: $recipient.email, prompt: "nome@esempio.it")
            }
        }
        .card(padding: 14)
    }
}

/// Sceglie un cliente e ne copia nome, indirizzo ed email.
private struct ClientChoice: View {
    @Environment(AppModel.self) private var model
    let name: String
    let pick: (ClientRecord) -> Void
    @State private var isOpen = false
    @State private var search = ""
    @State private var highlighted = 0
    @FocusState private var searchFocused: Bool

    private var matches: [ClientRecord] {
        model.store.clients.filter { search.isEmpty || $0.name.localizedStandardContains(search) }
            .sorted { $0.name.localizedCompare($1.name) == .orderedAscending }
    }

    var body: some View {
        Button("Scegli dai clienti", systemImage: "person.crop.circle") { isOpen = true }
            .buttonStyle(.glass)
            .fixedSize()
            .roundPopover(isPresented: $isOpen) { list }
    }

    private var list: some View {
        let matches = matches
        return VStack(spacing: 0) {
            PopoverSearchField(prompt: "Cerca un cliente", text: $search, isFocused: $searchFocused)
                .onKeyPress(.downArrow) { highlighted = min(highlighted + 1, max(matches.count - 1, 0)); return .handled }
                .onKeyPress(.upArrow) { highlighted = max(highlighted - 1, 0); return .handled }
                .onSubmit { if matches.indices.contains(highlighted) { choose(matches[highlighted]) } }
            Divider()
            if matches.isEmpty {
                Text("Nessun cliente con questo nome").font(.df(.callout)).foregroundStyle(.secondary).padding(20)
            }
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 2) {
                        ForEach(Array(matches.enumerated()), id: \.element.id) { index, client in
                            PopoverRow(isHighlighted: index == highlighted) { choose(client) } onHover: { highlighted = index } label: {
                                Text(client.name)
                                Spacer(minLength: 8)
                                if client.name == name { Image(systemName: "checkmark").fontWeight(.semibold) }
                            }
                            .id(client.id)
                        }
                    }
                }
                .contentMargins(8, for: .scrollContent)
                .frame(height: matches.isEmpty ? 0 : min(CGFloat(matches.count) * 36 + 14, 302))
                .clipped()
                .onChange(of: highlighted) { if matches.indices.contains(highlighted) { proxy.scrollTo(matches[highlighted].id) } }
            }
        }
        .frame(width: 310)
        .onAppear {
            search = ""
            highlighted = matches.firstIndex { $0.name == name } ?? 0
            searchFocused = true
        }
        .onChange(of: search) { highlighted = 0 }
    }

    private func choose(_ client: ClientRecord) {
        pick(client)
        isOpen = false
    }
}

// MARK: - Documento

private struct LetterDocumentPanel: View {
    @Bindable var desk: LetterDesk
    let preview: () -> Void
    let export: () -> Void

    var body: some View {
        let isClean = desk.current != nil && !desk.isDirty
        VStack(alignment: .leading, spacing: 16) {
            Text("Documento").font(.df(.headline)).frame(height: 30).accessibilityAddTraits(.isHeader)
            SheetField(title: "Luogo", text: $desk.draft.place, prompt: "Es: Torino")
            SheetDate(title: "Data", day: $desk.draft.day, proposed: Day.today, canClear: false)
            SheetField(title: "Firmatario (facoltativo)", text: $desk.draft.signatory, prompt: "Es: Il titolare")
            VStack(spacing: 12) {
                Toggle(isOn: $desk.draft.hasStamp.animation(Motion.smooth)) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Timbro Dieffe").font(.df(.callout).weight(.medium))
                        Text("Ragione sociale, indirizzo, P.IVA e contatti").font(.df(.footnote)).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .toggleStyle(.switch)
                .controlSize(.small)
                if desk.draft.hasStamp {
                    CompanyStamp(scale: 1.12)
                        .padding(.vertical, 14)
                        .frame(maxWidth: .infinity)
                        .background(.white, in: .rect(cornerRadius: 10))
                        .transition(.opacity)
                }
            }
            VStack(spacing: 8) {
                Button { save() } label: {
                    Label(isClean ? "Salvata" : "Salva", systemImage: isClean ? "checkmark" : "square.and.arrow.down").frame(maxWidth: .infinity)
                }
                .buttonStyle(.glassProminent)
                .keyboardShortcut("s")
                .disabled(!desk.draft.canSave || isClean)
                .help(desk.draft.canSave ? "Salva (⌘S)" : "Scrivi l'oggetto o il testo")
                HStack(spacing: 8) {
                    Button(action: preview) { Label("Anteprima", systemImage: "eye").frame(maxWidth: .infinity) }
                        .help("Salva e mostra il PDF")
                    Button(action: export) { Label("PDF", systemImage: "arrow.down.doc").frame(maxWidth: .infinity) }
                        .help("Salva ed esporta il PDF")
                }
                .buttonStyle(.glass)
                .disabled(!desk.draft.canSave)
            }
            .barControls()
            .padding(.top, 4)
        }
    }

    private func save() {
        Task {
            guard let record = await desk.save() else { return }
            withAnimation(Motion.smooth) { desk.message = "Comunicazione \(record.code) salvata" }
        }
    }
}

@MainActor
enum LetterExport {
    /// Il PDF su carta intestata lo prepara il server, identico a quello di sempre.
    static func file(_ record: LetterRecord) async throws -> URL {
        guard DataStore.shared.isLive else { return try PDFPreviewSheet.write(LetterPDF.data(record.draft, code: record.code), record.code) }
        return try await Server.shared.download("/api/communications/\(record.id)/pdf")
    }

    static func save(_ record: LetterRecord, _ desk: LetterDesk) async {
        await Account.reporting {
            guard FileSaver.save(try await file(record)) else { return }
            withAnimation(Motion.smooth) { desk.message = "PDF esportato" }
        }
    }
}

// MARK: - Archivio

private struct LetterArchive: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let desk: LetterDesk
    @State private var preview: LetterRecord?
    @State private var deleting: LetterRecord?

    var body: some View {
        let letters = model.store.letters
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Archivio comunicazioni").font(.dfSerif(size: 24)).accessibilityAddTraits(.isHeader)
                Text(Format.count(letters.count, "comunicazione salvata", "comunicazioni salvate")).font(.df(.callout)).foregroundStyle(.secondary)
            }
            if letters.isEmpty {
                ContentUnavailableView("Nessuna comunicazione salvata", systemImage: "envelope").frame(height: 200)
            } else {
                ScrollView {
                    VStack(spacing: 2) {
                        ForEach(letters) { letter in
                            row(letter).transition(.opacity)
                        }
                    }
                }
                .scrollBounceBehavior(.basedOnSize)
                .frame(maxHeight: 420)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, -10)
            }
            HStack {
                Spacer()
                Button("Chiudi") { dismiss() }
                    .buttonStyle(.glassProminent)
                    .keyboardShortcut(.defaultAction)
            }
            .controlSize(.large)
        }
        .padding(24)
        .frame(width: 600)
        .buttonBorderShape(.capsule)
        .onExitCommand { dismiss() }
        .sheet(item: $preview) { PDFPreviewSheet(letter: $0) }
        .modifier(DiscardAlert(desk: desk, isHere: desk.showArchive))
        .alert("Eliminare la comunicazione \(deleting?.code ?? "")?",
               isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }), presenting: deleting) { letter in
            Button("Elimina", role: .destructive) { withAnimation(Motion.smooth) { desk.delete(letter) } }
            Button("Annulla", role: .cancel) {}
        } message: { letter in
            Text("«\(letter.title)» non va nel cestino: non si può recuperare.")
        }
    }

    private func row(_ letter: LetterRecord) -> some View {
        RowShell(isSelected: desk.current?.id == letter.id) {
            HStack(spacing: 12) {
                Button { desk.start { $0.open(letter) } } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "envelope")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(Color.accentColor)
                            .frame(width: 34, height: 34)
                            .background(Color.accentColor.opacity(0.13), in: .rect(cornerRadius: 9))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(letter.title).font(.df(.body).weight(.semibold))
                            Text("\(letter.code) · \(Format.date(letter.createdAt))\(letter.detail.isEmpty ? "" : " · \(letter.detail)")")
                                .font(.df(.callout)).foregroundStyle(.secondary).monospacedDigit()
                        }
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .help("Apri")
                HStack(spacing: 2) {
                    Button("Mostra il PDF", systemImage: "eye") { preview = letter }.buttonStyle(RowIconButtonStyle()).help("Mostra il PDF")
                    Button("Duplica", systemImage: "plus.square.on.square") { desk.start { $0.duplicate(letter) } }
                        .buttonStyle(RowIconButtonStyle()).help("Duplica")
                    Button("Elimina", systemImage: "trash") { deleting = letter }.buttonStyle(RowIconButtonStyle(tint: .red)).help("Elimina")
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 9)
        }
    }
}

/// «Ci sono modifiche non salvate»: sta sulla finestra davanti, pagina o archivio.
private struct DiscardAlert: ViewModifier {
    @Bindable var desk: LetterDesk
    let isHere: Bool

    func body(content: Content) -> some View {
        content.alert("Ci sono modifiche non salvate", isPresented: Binding(get: { isHere && desk.pending != nil }, set: { if !$0 { desk.pending = nil } }),
                      presenting: desk.pending) { action in
            if desk.draft.canSave {
                Button("Salva e continua") {
                    Task {
                        guard await desk.save() != nil else { return }
                        withAnimation(Motion.smooth) { action(desk) }
                    }
                }
            }
            Button("Continua senza salvare", role: .destructive) { withAnimation(Motion.smooth) { action(desk) } }
            Button("Annulla", role: .cancel) {}
        } message: { _ in
            Text("Se continui senza salvare, le modifiche a questa comunicazione vanno perse.")
        }
    }
}

extension FocusedValues {
    @Entry var letterFormatter: LetterFormatter?
}
