import SwiftUI

/// La pagina Clienti (PROGETTO.md §7.6), come oggi: un elenco a tutta
/// larghezza; un clic apre la scheda del cliente in un foglio.
///
///     [Tutti 14] [Con preventivi 10] [Senza preventivi 4]     (Nome ⌄) (＋ Nuovo cliente)
///     ┌───────────────────────────────────────────────────────────────────────┐
///     │ (MR) Marco Rossi          Cucina open space…  Accettato  3 preventivi  27.890 € › │
///     │      ✉ marco…  ☎ +39 …                                                  accettati  │
///     └───────────────────────────────────────────────────────────────────────┘
struct ClientsScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private enum Filter: String, CaseIterable {
        case all = "Tutti", with = "Con preventivi", without = "Senza preventivi"

        func includes(_ entry: ClientEntry) -> Bool {
            switch self {
            case .all: true
            case .with: !entry.quotes.isEmpty
            case .without: entry.quotes.isEmpty
            }
        }
    }

    @State private var filter = Filter.all
    @AppStorage("clients.sort") private var sort: ClientSort = .recent
    /// La riga evidenziata: la muovono le frecce e resta sull'ultimo cliente aperto.
    @State private var list = QuoteListSelection()
    @State private var deleteRequest: String?
    @State private var width: CGFloat = 1100
    @FocusState private var listFocused: Bool
    @Namespace private var glass

    var body: some View {
        let found = model.store.clientEntries.filter { $0.matches(model.searchText) }
        let entries = found.filter(filter.includes).sorted(by: sort.areInOrder)
        let order = entries.map(\.id)
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    if entries.isEmpty { emptyState } else { rows(entries) }
                }
                .padding(.horizontal, Theme.pageMargin)
                .padding(.top, 14)
                .padding(.bottom, 32)
                .animation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion), value: order)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
                .pageEntrance()
            }
            .scrollEdgeEffectStyle(.soft, for: .top)
            .focusable()
            .focusEffectDisabled()
            .focused($listFocused)
            .onKeyPress(.upArrow, phases: [.down, .repeat]) { _ in move(-1, in: order, proxy) }
            .onKeyPress(.downArrow, phases: [.down, .repeat]) { _ in move(1, in: order, proxy) }
            .onKeyPress(.return) {
                guard let id = list.ids.first else { return .ignored }
                model.showClient(id)
                return .handled
            }
            .onKeyPress(.escape) {
                guard !list.ids.isEmpty else { return .ignored }
                highlight(nil)
                return .handled
            }
            .onKeyPress(keys: [.delete, .deleteForward, "\u{7F}"]) { _ in
                guard let id = list.ids.first else { return .ignored }
                deleteRequest = id
                return .handled
            }
            .onChange(of: model.createdClient) { _, id in
                guard let id else { return }
                model.createdClient = nil
                reveal(id, proxy)
            }
        }
        .safeAreaBar(edge: .top) {
            if !model.store.clients.isEmpty {
                bar(found)
                    .padding(.horizontal, Theme.pageMargin)
                    .padding(.vertical, 10)
            }
        }
        .onChange(of: order) { _, order in list.keep(Set(order)) }
        // Chiuso il foglio, le frecce tornano subito a muovere l'elenco.
        .onChange(of: model.clientSheet == nil) { _, closed in if closed { listFocused = true } }
        .modifier(DeleteClientAlert(request: $deleteRequest) { id in
            withAnimation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion)) { model.store.deleteClient(id) }
        })
    }

    // MARK: Filtri, ordine, nuovo

    private func bar(_ found: [ClientEntry]) -> some View {
        ViewThatFits(in: .horizontal) {
            barRow(found, compact: false)
            barRow(found, compact: true)
        }
    }

    private func barRow(_ found: [ClientEntry], compact: Bool) -> some View {
        HStack(spacing: 12) {
            GlassEffectContainer(spacing: 6) {
                HStack(spacing: 6) {
                    ForEach(Filter.allCases, id: \.self) { item in
                        GlassFilterChip(title: item.rawValue, count: found.filter(item.includes).count,
                                        isSelected: filter == item, id: item.rawValue, namespace: glass) {
                            withAnimation(Motion.resolve(Motion.glass, reduceMotion: reduceMotion)) { filter = item }
                        }
                    }
                }
            }
            .fixedSize()
            Spacer(minLength: 8)
            HStack(spacing: 8) {
                Menu {
                    Picker("Ordina per", selection: $sort) {
                        ForEach(ClientSort.allCases) { Text($0.label).tag($0) }
                    }
                    .pickerStyle(.inline)
                } label: {
                    Label(sort.label, systemImage: "arrow.up.arrow.down")
                        .labelStyle(compact ? AnyLabelStyle(.iconOnly) : AnyLabelStyle(.titleAndIcon))
                        .lineLimit(1)
                }
                .menuStyle(.button)
                .buttonStyle(.glass)
                .fixedSize()
                .help("Ordina i clienti")

                Button("Nuovo cliente", systemImage: "plus") { model.clientSheet = .init(start: .new) }
                    .buttonStyle(.glassProminent)
                    .fixedSize()
            }
            .barControls()
        }
    }

    // MARK: Elenco

    private func rows(_ entries: [ClientEntry]) -> some View {
        LazyVStack(spacing: 0) {
            ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                VStack(spacing: 0) {
                    if index > 0 {
                        Divider().padding(.leading, ClientRow.textInset).padding(.trailing, 12)
                            .opacity(list.ids.contains(entry.id) || list.ids.contains(entries[index - 1].id) ? 0 : 1)
                    }
                    row(entry)
                }
                .id(entry.id)
                .transition(.opacity)
            }
        }
        .padding(4)
        .background(Theme.cardFill, in: .rect(cornerRadius: Theme.cardRadius))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.cardRadius).strokeBorder(Theme.hairline, lineWidth: 0.5)
        }
    }

    private func row(_ entry: ClientEntry) -> some View {
        let isSelected = list.ids.contains(entry.id)
        return RowShell(isSelected: isSelected) {
            ClientRow(entry: entry, compact: width < ClientRow.compactWidth)
        }
        .onTapGesture { open(entry.id) }
        .contextMenu { contextMenu(entry.client) }
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityHint("Apre la scheda del cliente")
        .accessibilityAction { open(entry.id) }
    }

    @ViewBuilder
    private func contextMenu(_ client: ClientRecord) -> some View {
        Button("Mostra scheda", systemImage: "person.text.rectangle") { open(client.id) }
        Button("Modifica…", systemImage: "pencil") {
            highlight(client.id)
            model.clientSheet = .init(start: .edit(client.id))
        }
        if client.email != nil || client.phone != nil { Divider() }
        if let email = client.email {
            Button("Scrivi un'email", systemImage: "envelope") { ClientLinks.email(email) }
            Button("Copia email", systemImage: "doc.on.doc") { ClientLinks.copy(email) }
        }
        if let phone = client.phone {
            Button("Chiama", systemImage: "phone") { ClientLinks.call(phone) }
            Button("Copia telefono", systemImage: "doc.on.doc") { ClientLinks.copy(phone) }
        }
        Divider()
        Button("Elimina…", systemImage: "trash", role: .destructive) { deleteRequest = client.id }
    }

    private func open(_ id: String) {
        listFocused = true
        highlight(id)
        model.showClient(id)
    }

    private func highlight(_ id: String?) {
        withAnimation(Motion.resolve(Motion.snappy, reduceMotion: reduceMotion)) {
            if let id { list.select(id) } else { list.clear() }
        }
    }

    private func move(_ step: Int, in order: [String], _ proxy: ScrollViewProxy) -> KeyPress.Result {
        guard !order.isEmpty else { return .ignored }
        withAnimation(Motion.resolve(Motion.snappy, reduceMotion: reduceMotion)) {
            if let id = list.move(step, in: order, extend: false) { proxy.scrollTo(id) }
        }
        return .handled
    }

    /// Un cliente nuovo si vede sempre: se un filtro o la ricerca lo nascondono, si tolgono.
    private func reveal(_ id: String, _ proxy: ScrollViewProxy) {
        if let entry = model.store.clientEntries.first(where: { $0.id == id }) {
            if !filter.includes(entry) { filter = .all }
            if !entry.matches(model.searchText) { model.searchText = "" }
        }
        Task {
            // Un giro dopo: la riga deve essere già nell'elenco.
            withAnimation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion)) {
                list.select(id)
                proxy.scrollTo(id, anchor: .center)
            }
        }
    }

    // MARK: Niente da mostrare

    private var emptyState: some View {
        Group {
            if model.store.clients.isEmpty {
                ContentUnavailableView {
                    Label("Nessun cliente ancora", systemImage: "person.2")
                } description: {
                    Text("Aggiungi il primo cliente: lo ritrovi quando fai un preventivo.")
                } actions: {
                    Button("Nuovo cliente", systemImage: "plus") { model.clientSheet = .init(start: .new) }
                        .buttonStyle(.glassProminent)
                        .controlSize(.large)
                }
            } else if model.searchText.trimmingCharacters(in: .whitespaces).isEmpty {
                ContentUnavailableView {
                    Label(filter == .without ? "Tutti hanno un preventivo" : "Nessun cliente", systemImage: "person.2")
                } description: {
                    Text(filter == .without ? "Non ci sono clienti senza preventivi." : "Nessun cliente con questo filtro.")
                } actions: {
                    Button("Mostra tutti") {
                        withAnimation(Motion.resolve(Motion.glass, reduceMotion: reduceMotion)) { filter = .all }
                    }
                    .buttonStyle(.glass)
                    .controlSize(.large)
                }
            } else {
                ContentUnavailableView.search(text: model.searchText)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 40)
    }
}

// MARK: - Riga

/// Una riga: iniziali, nome e contatti, poi in colonna l'ultimo preventivo con
/// il suo stato, quanti sono e quanto è stato accettato.
struct ClientRow: View {
    let entry: ClientEntry
    var compact = false

    /// Da qui parte il testo (e la linea tra le righe): 7 + iniziali + 12.
    static let textInset: CGFloat = 57
    /// Sotto questa larghezza l'ultimo preventivo non ci sta.
    static let compactWidth: CGFloat = 960

    private var client: ClientRecord { entry.client }

    var body: some View {
        HStack(spacing: 12) {
            ClientAvatar(client: client, size: 38)
            VStack(alignment: .leading, spacing: 2) {
                Text(client.name)
                    .font(.df(.body).weight(.semibold))
                    .lineLimit(1)
                contacts
                    .font(.df(.callout))
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if !compact, let last = entry.quotes.first {
                Text(last.title)
                    .font(.df(.callout))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .frame(width: 220, alignment: .trailing)
                    .help("Ultimo preventivo: \(last.title)")
                StatusBadge(status: last.status)
                    .frame(width: QuoteRowMetrics.status, alignment: .leading)
            }
            Text(entry.quotes.isEmpty ? "Nessuno" : Format.count(entry.quotes.count, "preventivo", "preventivi"))
                .font(.df(.callout))
                .monospacedDigit()
                .foregroundStyle(entry.quotes.isEmpty ? .tertiary : .secondary)
                .lineLimit(1)
                .frame(width: 96, alignment: .leading)
            VStack(alignment: .trailing, spacing: 2) {
                if entry.accepted > 0 {
                    Text(Format.currency(entry.accepted))
                        .font(.df(.body).weight(.bold))
                        .monospacedDigit()
                        .contentTransition(.numericText(value: entry.accepted))
                    Text("accettati")
                        .font(.df(.callout))
                        .foregroundStyle(.secondary)
                }
            }
            .lineLimit(1)
            .frame(width: QuoteRowMetrics.total, alignment: .trailing)
            Image(systemName: "chevron.right")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        }
        .padding(.vertical, 8)
        .padding(.leading, 7)
        .padding(.trailing, 10)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var contacts: some View {
        if client.email != nil || client.phone != nil {
            HStack(spacing: 14) {
                if let phone = client.phone { contact(phone, "phone").fixedSize() }
                if let email = client.email { contact(email, "envelope") }
            }
        } else {
            Text(client.address ?? client.vatNumber ?? "Nessun contatto").lineLimit(1)
        }
    }

    private func contact(_ text: String, _ symbol: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: symbol).font(.system(size: 11)).accessibilityHidden(true)
            Text(text).lineLimit(1).truncationMode(.middle)
        }
    }
}

/// Le iniziali in un cerchio blu leggero, come oggi.
struct ClientAvatar: View {
    let client: ClientRecord
    let size: CGFloat
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        // Nello scuro il blu dell'app, sulle lettere, si legge poco: uno più chiaro.
        let ink = scheme == .dark ? Color(hex: 0x9DB8FF) : .accentColor
        Text(client.initials)
            .font(.system(size: size * 0.37, weight: .semibold))
            .foregroundStyle(ink)
            .frame(width: size, height: size)
            .background(ink.opacity(scheme == .dark ? 0.18 : 0.12), in: .circle)
            .accessibilityHidden(true)
    }
}
