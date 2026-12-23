import SwiftUI

/// Con che cosa si apre il foglio del cliente.
struct ClientSheetRequest: Identifiable, Equatable {
    enum Start: Equatable { case new, detail(String), edit(String) }
    let id = UUID()
    let start: Start
}

/// Il foglio del cliente. «Modifica» non apre un secondo foglio: il contenuto
/// cambia dentro lo stesso, e salvando (o annullando) si torna alla scheda.
struct ClientSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let start: ClientSheetRequest.Start
    @State private var isEditing = false
    /// L'ultima versione vista: mentre il foglio si chiude dopo «Elimina» non resta vuoto.
    @State private var lastSeen: ClientEntry?

    private var clientID: String? {
        switch start {
        case .new: nil
        case .detail(let id), .edit(let id): id
        }
    }

    private var entry: ClientEntry? {
        model.store.clientEntries.first { $0.id == clientID } ?? lastSeen
    }

    var body: some View {
        Group {
            if start == .new {
                ClientForm(editing: nil, cancel: { dismiss() }) { draft in
                    Task {
                        await Account.reporting {
                            let id = try await model.store.createClient(draft)
                            dismiss()
                            model.createdClient = id
                        }
                    }
                }
            } else if case .edit(let id) = start, let client = entry?.client {
                // Dal clic destro: finito, si torna all'elenco.
                ClientForm(editing: client, cancel: { dismiss() }) { draft in
                    model.store.updateClient(id, with: draft)
                    dismiss()
                }
            } else if let entry {
                if isEditing {
                    ClientForm(editing: entry.client, cancel: { show(editing: false) }) { draft in
                        model.store.updateClient(entry.id, with: draft)
                        show(editing: false)
                    }
                    .transition(Self.swap)
                } else {
                    ClientCard(entry: entry, edit: { show(editing: true) })
                        .transition(Self.swap)
                }
            }
        }
        .frame(width: 640)
        // In modifica Esc è «Annulla» e torna alla scheda: il Mac, da solo, chiuderebbe tutto.
        .interactiveDismissDisabled(isEditing)
        .onAppear { lastSeen = entry }
        .onChange(of: entry) { _, entry in if let entry { lastSeen = entry } }
    }

    /// Prima esce uno, poi entra l'altro: i due contenuti non si vedono mai sovrapposti.
    private static let swap = AnyTransition.asymmetric(
        insertion: .opacity.animation(.easeOut(duration: 0.22).delay(0.12)),
        removal: .opacity.animation(.easeOut(duration: 0.1)))

    private func show(editing: Bool) {
        withAnimation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion)) { isEditing = editing }
    }
}

// MARK: - Scheda

/// Chi è, come contattarlo, i suoi preventivi.
private struct ClientCard: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let entry: ClientEntry
    let edit: () -> Void
    @State private var deleteRequest: String?
    @State private var contentHeight: CGFloat = 400

    private var client: ClientRecord { entry.client }

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(.horizontal, 24)
                .padding(.top, 24)
                .padding(.bottom, 16)
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    details
                    quotes
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 2)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(height: min(contentHeight, 440))
            footer
                .padding(.horizontal, 24)
                .padding(.vertical, 18)
        }
        .modifier(DeleteClientAlert(request: $deleteRequest) { id in
            dismiss()
            model.store.deleteClient(id)
        })
    }

    private var header: some View {
        HStack(spacing: 14) {
            ClientAvatar(client: client, size: 54)
            VStack(alignment: .leading, spacing: 3) {
                Text(client.name)
                    .font(.dfSerif(size: 24))
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Cliente dal \(Format.date(client.createdAt))")
                    .font(.df(.callout))
                    .foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
        }
    }

    // MARK: Contatti

    private struct Detail: Identifiable {
        let label: String
        let value: String
        var action: (title: String, run: () -> Void)?
        var id: String { label }
    }

    private var rows: [Detail] {
        var rows: [Detail] = []
        if let phone = client.phone { rows.append(.init(label: "Telefono", value: phone, action: ("Chiama", { ClientLinks.call(phone) }))) }
        if let email = client.email { rows.append(.init(label: "Email", value: email, action: ("Scrivi", { ClientLinks.email(email) }))) }
        if let address = client.address {
            rows.append(.init(label: "Indirizzo", value: address, action: ("Apri nella mappa", { ClientLinks.map(address) })))
        }
        if let vat = client.vatNumber { rows.append(.init(label: "P.IVA / CF", value: vat)) }
        return rows
    }

    @ViewBuilder
    private var details: some View {
        let rows = self.rows
        VStack(alignment: .leading, spacing: 0) {
            if rows.isEmpty {
                HStack {
                    Text("Nessun contatto").foregroundStyle(.secondary)
                    Spacer()
                    Button("Aggiungi…", action: edit).buttonStyle(.link)
                }
                .font(.df(.body))
                .padding(.vertical, 11)
            }
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                if index > 0 { Divider() }
                DetailRow(label: row.label, value: row.value, action: row.action)
            }
            if let notes = client.notes {
                Divider()
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text("Note")
                        .foregroundStyle(.secondary)
                        .frame(width: DetailRow.labelWidth, alignment: .leading)
                    Text(notes)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .font(.df(.body))
                .padding(.vertical, 11)
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.horizontal, 14)
        .background(Theme.cardFill, in: .rect(cornerRadius: Theme.cardRadius))
        .overlay { RoundedRectangle(cornerRadius: Theme.cardRadius).strokeBorder(Theme.hairline, lineWidth: 0.5) }
    }

    // MARK: Preventivi collegati

    private var quotes: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("Preventivi collegati")
                    .font(.df(.title3).weight(.semibold))
                Text("\(entry.quotes.count)")
                    .font(.df(.title3).weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(.tertiary)
                Spacer(minLength: 8)
                if entry.accepted > 0 {
                    Text("Accettati \(Text(Format.currency(entry.accepted)).foregroundStyle(.primary).fontWeight(.semibold))")
                        .font(.df(.callout))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }
            if entry.quotes.isEmpty {
                Text("Nessun preventivo collegato a questo cliente.")
                    .font(.df(.callout))
                    .foregroundStyle(.secondary)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(entry.quotes.enumerated()), id: \.element.id) { index, quote in
                        if index > 0 { Divider().padding(.leading, 57).padding(.trailing, 12) }
                        Button {
                            dismiss()
                            model.openQuote(quote.id)
                        } label: {
                            RowShell(isSelected: false) { LinkedQuoteRow(quote: quote) }
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint("Apre il preventivo")
                    }
                }
                .padding(4)
                .background(Theme.cardFill, in: .rect(cornerRadius: Theme.cardRadius))
                .overlay { RoundedRectangle(cornerRadius: Theme.cardRadius).strokeBorder(Theme.hairline, lineWidth: 0.5) }
            }
        }
    }

    private var footer: some View {
        HStack(spacing: 10) {
            Button("Elimina…", role: .destructive) { deleteRequest = client.id }
                .buttonStyle(.glass)
                .foregroundStyle(.red)
            Spacer()
            Button("Nuovo preventivo", systemImage: "plus") {
                dismiss()
                // Un foglio per volta: il nuovo entra quando questo è uscito.
                Task {
                    try? await Task.sleep(for: .milliseconds(350))
                    model.quoteSheet = .new(client: client.id)
                }
            }
            .buttonStyle(.glass)
            .help("Crea un preventivo per questo cliente")
            Button("Modifica", action: edit)
                .buttonStyle(.glass)
                .keyboardShortcut("e")
                .help("Modifica i dati del cliente (⌘E)")
            Button("Chiudi") { dismiss() }
                .buttonStyle(.glassProminent)
                .keyboardShortcut(.defaultAction)
        }
        .controlSize(.large)
        // Esc chiude, anche se il pulsante risponde a Invio.
        .background { Button("") { dismiss() }.keyboardShortcut(.cancelAction).opacity(0).accessibilityHidden(true) }
    }
}

/// Telefono, email…: il valore, copia (al passaggio del puntatore) e l'azione.
private struct DetailRow: View {
    static let labelWidth: CGFloat = 84
    let label: String
    let value: String
    let action: (title: String, run: () -> Void)?
    @State private var hovering = false
    @State private var copied = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(label)
                .foregroundStyle(.secondary)
                .frame(width: Self.labelWidth, alignment: .leading)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(value)
                    .monospacedDigit()
                    .lineLimit(2)
                Button {
                    ClientLinks.copy(value)
                    copied = true
                } label: {
                    Image(systemName: copied ? "checkmark" : "doc.on.doc")
                        .font(.system(size: 12, weight: .medium))
                        .contentTransition(.symbolEffect(.replace))
                        .foregroundStyle(copied ? .green : .secondary)
                        .frame(width: 20, height: 16)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .opacity(hovering || copied ? 1 : 0)
                .help("Copia")
                .accessibilityLabel("Copia \(label)")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let action {
                Button(action.title, action: action.run).buttonStyle(.link).fixedSize()
            }
        }
        .font(.df(.body))
        .padding(.vertical, 11)
        .contentShape(.rect)
        .onHover { hovering = $0 }
        .animation(Motion.snappy, value: hovering)
        .animation(Motion.snappy, value: copied)
        .task(id: copied) {
            guard copied else { return }
            try? await Task.sleep(for: .seconds(1.4))
            copied = false
        }
    }
}

private struct LinkedQuoteRow: View {
    let quote: QuoteSummary

    var body: some View {
        let tint: Color = quote.isExtra ? .orange : quote.status.color
        HStack(spacing: 12) {
            Image(systemName: quote.isExtra ? "doc.badge.plus" : "doc.text")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(tint)
                .frame(width: QuoteRowMetrics.icon, height: QuoteRowMetrics.icon)
                .background(tint.opacity(0.13), in: .rect(cornerRadius: 9))
            VStack(alignment: .leading, spacing: 2) {
                Text(quote.title)
                    .font(.df(.body).weight(.medium))
                    .lineLimit(1)
                Text("\(quote.code) · \(Format.date(quote.createdAt))")
                    .font(.df(.callout))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            StatusBadge(status: quote.status)
                .frame(width: 84, alignment: .leading)
            Text(Format.currency(quote.total))
                .font(.df(.body).weight(.semibold))
                .monospacedDigit()
                .lineLimit(1)
                .frame(width: 104, alignment: .trailing)
        }
        .padding(7)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Nuovo / Modifica

/// Gli stessi campi di oggi. «Salva» non è mai spento: se manca qualcosa lo
/// dice accanto al campo e ci porta il cursore.
private struct ClientForm: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let editing: ClientRecord?
    let cancel: () -> Void
    let save: (ClientDraft) -> Void

    private enum Field: Hashable { case name, vat, phone, email, address, notes }
    @State private var draft: ClientDraft
    @State private var triedToSave = false
    @FocusState private var focus: Field?

    init(editing: ClientRecord?, cancel: @escaping () -> Void, save: @escaping (ClientDraft) -> Void) {
        self.editing = editing
        self.cancel = cancel
        self.save = save
        _draft = State(initialValue: editing.map(ClientDraft.init) ?? ClientDraft())
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(editing == nil ? "Nuovo cliente" : "Modifica cliente")
                .font(.dfSerif(size: 24))
                .accessibilityAddTraits(.isHeader)
                .padding(.bottom, 2)
            field("Nome o ragione sociale", $draft.name, prompt: "Mario Rossi Srl", .name,
                  error: triedToSave ? draft.nameError : nil, warning: duplicate)
            HStack(alignment: .top, spacing: 14) {
                field("P.IVA o codice fiscale", $draft.vatNumber, prompt: "IT…", .vat)
                field("Telefono", $draft.phone, prompt: "+39 …", .phone)
            }
            field("Email", $draft.email, prompt: "cliente@email.com", .email,
                  error: triedToSave || focus != .email ? draft.emailError : nil)
            field("Indirizzo", $draft.address, prompt: "Via Roma 1, 10100 Torino", .address)
            VStack(alignment: .leading, spacing: 6) {
                label("Note interne, non si vedono nei preventivi")
                TextEditor(text: $draft.notes)
                    .font(.df(.body))
                    .scrollContentBackground(.hidden)
                    .focused($focus, equals: .notes)
                    // Tab passa al campo dopo, non scrive uno spazio nelle note.
                    .onKeyPress(.tab) { focus = .name; return .handled }
                    .padding(.horizontal, 7)
                    .padding(.vertical, 8)
                    .frame(height: 78)
                    .modifier(FieldShape(isFocused: focus == .notes, hasError: false))
                    .accessibilityLabel("Note interne")
            }
            HStack(spacing: 10) {
                Spacer()
                Button("Annulla", role: .cancel, action: cancel)
                    .buttonStyle(.glass)
                    .keyboardShortcut(.cancelAction)
                Button(editing == nil ? "Crea cliente" : "Salva", action: submit)
                    .buttonStyle(.glassProminent)
                    .keyboardShortcut(.defaultAction)
            }
            .controlSize(.large)
            .padding(.top, 4)
        }
        .padding(24)
        .onExitCommand(perform: cancel)
        .animation(Motion.resolve(Motion.snappy, reduceMotion: reduceMotion), value: triedToSave)
        .animation(Motion.resolve(Motion.snappy, reduceMotion: reduceMotion), value: focus)
        // Un attimo dopo: mentre il foglio o la scheda cambiano, il campo non accetta ancora il cursore.
        .task {
            try? await Task.sleep(for: .milliseconds(120))
            focus = .name
        }
    }

    /// Solo un avviso: due clienti con lo stesso nome possono esistere.
    private var duplicate: String? {
        guard let name = ClientDraft.clean(draft.name) else { return nil }
        let exists = model.store.clients.contains {
            $0.id != editing?.id && $0.name.localizedCaseInsensitiveCompare(name) == .orderedSame
        }
        return exists ? "C'è già un cliente con questo nome" : nil
    }

    private func submit() {
        triedToSave = true
        if draft.nameError != nil { focus = .name } else if draft.emailError != nil { focus = .email } else { save(draft) }
    }

    private func label(_ text: String) -> some View {
        Text(text).font(.df(.footnote).weight(.medium)).foregroundStyle(.secondary)
    }

    private func field(_ title: String, _ text: Binding<String>, prompt: String, _ field: Field,
                       error: String? = nil, warning: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            label(title)
            TextField(title, text: text, prompt: Text(prompt))
                .labelsHidden()
                .textFieldStyle(.plain)
                .font(.df(.body))
                .focused($focus, equals: field)
                .padding(.horizontal, 12)
                .frame(height: 36)
                .modifier(FieldShape(isFocused: focus == field, hasError: error != nil))
                .contentShape(.rect)
                .onTapGesture { focus = field }
            if let message = error ?? warning {
                Label(message, systemImage: "exclamationmark.circle.fill")
                    .font(.df(.footnote))
                    .foregroundStyle(error != nil ? Color.red : Theme.extraInk)
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct FieldShape: ViewModifier {
    let isFocused: Bool
    let hasError: Bool

    func body(content: Content) -> some View {
        content
            .background(Color.primary.opacity(0.06), in: .rect(cornerRadius: 10))
            .overlay {
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(hasError ? Color.red : Color.accentColor, lineWidth: 1.5)
                    .opacity(hasError || isFocused ? 1 : 0)
            }
    }
}

// MARK: - In comune

/// La conferma prima di eliminare, con le parole di oggi. Qui il cestino non c'è.
struct DeleteClientAlert: ViewModifier {
    @Environment(AppModel.self) private var model
    @Binding var request: String?
    let delete: (String) -> Void

    func body(content: Content) -> some View {
        let entry = model.store.clientEntries.first { $0.id == request }
        content.alert("Eliminare «\(entry?.client.name ?? "")»?",
                      isPresented: Binding(get: { request != nil }, set: { if !$0 { request = nil } }),
                      presenting: entry) { entry in
            Button("Elimina", role: .destructive) { delete(entry.id) }
            Button("Annulla", role: .cancel) {}
        } message: { entry in
            Text(Self.message(entry.quotes.count))
        }
    }

    static func message(_ count: Int) -> String {
        switch count {
        case 0: "Il cliente non va nel cestino: non si può recuperare."
        case 1: "Ha 1 preventivo collegato, che resterà senza cliente. Il cliente non va nel cestino: non si può recuperare."
        default: "Ha \(count) preventivi collegati, che resteranno senza cliente. Il cliente non va nel cestino: non si può recuperare."
        }
    }
}

/// Email, telefono e mappa si aprono nelle app del Mac.
@MainActor
enum ClientLinks {
    static func email(_ address: String) { open("mailto", path: address) }
    /// Il Mac chiama con FaceTime, passando dall'iPhone.
    static func call(_ phone: String) { open("tel", path: phone.filter { $0.isNumber || $0 == "+" }) }

    static func map(_ address: String) {
        var parts = URLComponents(string: "maps://")!
        parts.queryItems = [URLQueryItem(name: "q", value: address)]
        if let url = parts.url { NSWorkspace.shared.open(url) }
    }

    static func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    private static func open(_ scheme: String, path: String) {
        var parts = URLComponents()
        parts.scheme = scheme
        parts.path = path
        if let url = parts.url { NSWorkspace.shared.open(url) }
    }
}
