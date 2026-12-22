import SwiftUI

/// Intestazione del preventivo, come nell'app di oggi: codice e autore, titolo
/// grande che si modifica sul posto, quattro riquadri, note generali.
/// Al posto dell'IVA (che ora si sceglie solo nel riepilogo) c'è lo Stato.
struct EditorHeader: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("editor.headerCollapsed") private var collapsed = false
    let model: QuoteEditorModel
    let focus: EditorFocus
    let fourAcross: Bool

    private var quote: EditorQuote { model.head }

    var body: some View {
        Column {
            top
            title
            if collapsed {
                Text([quote.clientName, quote.siteAddress].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.df(.callout))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .padding(.top, 2)
            } else {
                tiles
                    .padding(.top, 14)
                notes
                    .padding(.top, 14)
            }
        }
        .card(padding: 18)
    }

    // MARK: Codice e titolo

    private var top: some View {
        HStack(spacing: 8) {
            Text(quote.code)
                .font(.system(size: 12.5, weight: .semibold, design: .monospaced))
                .foregroundStyle(Color.accentColor)
                .textSelection(.enabled)
            if quote.isExtra { TagLabel(text: "Extra", color: .orange) }
            Text("Creato il \(Format.date(quote.createdAt)) da \(quote.authorName)")
                .font(.df(.footnote))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer(minLength: 0)
            Button {
                withAnimation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion)) { collapsed.toggle() }
            } label: {
                Label(collapsed ? "Mostra l'intestazione" : "Comprimi l'intestazione", systemImage: "chevron.up")
                    .rotationEffect(.degrees(collapsed ? 180 : 0))
            }
            .buttonStyle(RowIconButtonStyle())
            .help(collapsed ? "Mostra l'intestazione" : "Comprimi l'intestazione")
        }
        .frame(height: 26)
    }

    private var title: some View {
        InlineTextField(label: "Titolo del preventivo", placeholder: "Titolo del preventivo",
                        text: model.binding(\.title), field: .title, focus: focus, isReadOnly: model.isReadOnly,
                        multiline: true, vertical: 4)
            .font(.dfSerif(size: 28, weight: .semibold))
            // Il testo del titolo parte allineato al codice: il riquadro sporge.
            .padding(.horizontal, -EditorMetrics.inset)
            .padding(.top, 2)
    }

    // MARK: Riquadri

    private var tiles: some View {
        let layout = fourAcross
            ? AnyLayout(WeightedRow(spacing: 10, weights: [1.05, 1.35, 1, 1]))
            : AnyLayout(TwoByTwo(spacing: 10))
        return layout {
            Tile(title: "Cliente", symbol: "person") { client }
            Tile(title: "Cantiere", symbol: "mappin.and.ellipse") { site }
            Tile(title: "Validità", symbol: "calendar", tone: validity.color) { validityContent }
            Tile(title: "Stato", symbol: "circle.dashed") { status }
        }
    }

    private var client: some View {
        VStack(alignment: .leading, spacing: 4) {
            ClientPicker(model: model)
            if quote.clientName != nil {
                TileLink("Scheda cliente", symbol: "person.text.rectangle") { openClient() }
            }
        }
    }

    private var site: some View {
        VStack(alignment: .leading, spacing: 4) {
            InlineTextField(label: "Indirizzo del cantiere", placeholder: "Via e numero civico, città",
                            text: model.binding(\.siteAddress), field: .address, focus: focus, isReadOnly: model.isReadOnly,
                            multiline: true)
                .font(.df(.headline))
                .padding(.horizontal, -EditorMetrics.inset)
            if !quote.siteAddress.isEmpty {
                TileLink("Apri nella mappa", symbol: "map") { openMap() }
            }
        }
    }

    private var validityContent: some View {
        VStack(alignment: .leading, spacing: 4) {
            ValidityPicker(model: model)
            Text(validity.text)
                .font(.df(.footnote))
                .foregroundStyle(validity.color ?? Color.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var status: some View {
        VStack(alignment: .leading, spacing: 4) {
            StatusMenu(model: model) {
                TilePickerLabel(text: quote.status.label, dot: quote.status.color, isReadOnly: false)
            }
            Text(statusDetail)
                .font(.df(.footnote))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var statusDetail: String {
        if let signature = quote.signature, quote.status == .accepted { return "Firmato il \(Format.date(signature.date))" }
        switch quote.status {
        case .draft: return "Non ancora inviato"
        case .sent: return quote.publicLinkActive ? "Il cliente può aprirlo dal link" : "Nessun link attivo"
        case .accepted: return "Senza firma"
        case .rejected: return "Non accettato dal cliente"
        case .archived: return "Messo da parte"
        }
    }

    private var validity: ValidityInfo { ValidityInfo(quote.validUntil) }

    private func openMap() {
        var parts = URLComponents(string: "maps://")!
        parts.queryItems = [URLQueryItem(name: "q", value: quote.siteAddress)]
        if let url = parts.url { NSWorkspace.shared.open(url) }
    }

    @Environment(AppModel.self) private var app
    /// La scheda si apre sopra il preventivo: chiudendola si è ancora qui.
    private func openClient() {
        if let id = quote.clientID { app.showClient(id) }
    }

    // MARK: Note

    private var notes: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("Note generali, stampate in fondo al preventivo")
                .font(.df(.footnote))
                .foregroundStyle(.secondary)
            InlineTextField(label: "Note generali", placeholder: "Es. detrazioni, condizioni, esclusioni…",
                            text: model.binding(\.notes), field: .notes, focus: focus, isReadOnly: model.isReadOnly,
                            multiline: true, returnBreaksLine: true, quiet: false, horizontal: 10, vertical: 8)
                .font(.df(.callout))
                .lineSpacing(2)
            if let warning = vatWarning {
                Label(warning, systemImage: "exclamationmark.triangle.fill")
                    .font(.df(.footnote))
                    .foregroundStyle(.orange)
                    .transition(.opacity)
            }
        }
    }

    /// Le note parlano di un'IVA diversa da quella scelta (stessa regola del sito).
    private var vatWarning: String? {
        // Confini di parola «semplici»: con quelli di Swift «l'IVA» conta come una parola sola.
        let pattern = /(?i)\biva\b[^\n\d%]{0,25}(\d{1,2})(?:[.,]\d+)?\s*%|(\d{1,2})(?:[.,]\d+)?\s*%[^\n\d]{0,12}\biva\b/.wordBoundaryKind(.simple)
        let found = Set(quote.notes.matches(of: pattern).compactMap { ($0.1 ?? $0.2).flatMap { Double($0) } }).filter { $0 != quote.vatRate }
        guard !found.isEmpty else { return nil }
        let list = found.sorted().map { "\(Int($0))%" }.joined(separator: " e al ")
        let chosen = quote.vatRate == 0 ? "«Esente»" : "al \(Int(quote.vatRate))%"
        return "Attenzione: le note parlano di IVA al \(list), ma l'aliquota scelta è \(chosen)."
    }
}

/// Testo e colore della validità, con le regole del sito.
struct ValidityInfo {
    let text: String
    let color: Color?

    init(_ date: Date?) {
        guard let date else {
            text = "Il cliente non sa fino a quando vale"
            color = .orange
            return
        }
        let calendar = Calendar.current
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: .now), to: calendar.startOfDay(for: date)).day ?? 0
        switch days {
        case ..<0:
            text = "Scaduto da \(Format.count(-days, "giorno", "giorni"))"
            color = .red
        case 0:
            text = "Scade oggi"
            color = .orange
        case 1...7:
            text = "Scade tra \(Format.count(days, "giorno", "giorni"))"
            color = .orange
        default:
            text = "Ancora \(days) giorni"
            color = nil
        }
    }
}

// MARK: - Riquadri

private struct Tile<Content: View>: View {
    let title: String
    let symbol: String
    var tone: Color?
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                Image(systemName: symbol)
                    .font(.system(size: 12))
                    .frame(width: 15)
                Text(title)
            }
            .font(.df(.footnote))
            .foregroundStyle(tone ?? Color.secondary)
            content
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background((tone ?? Color.primary).opacity(tone == nil ? 0.04 : 0.1), in: .rect(cornerRadius: 10))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }
}

/// Il valore di un riquadro che apre una tendina: testo, freccia, velo al passaggio.
struct TilePickerLabel: View {
    let text: String
    var dot: Color?
    var isPlaceholder = false
    let isReadOnly: Bool

    var body: some View {
        HStack(spacing: 7) {
            if let dot { Circle().fill(dot).frame(width: 9, height: 9) }
            Text(text)
                .font(.df(.headline))
                .foregroundStyle(isPlaceholder ? .secondary : .primary)
                .lineLimit(1)
            Spacer(minLength: 0)
            if !isReadOnly {
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
        }
        .modifier(FieldBox(isFocused: false, isReadOnly: isReadOnly))
        .padding(.horizontal, -EditorMetrics.inset)
    }
}

private struct TileLink: View {
    let title: String
    let symbol: String
    let action: () -> Void
    @State private var hovering = false

    init(_ title: String, symbol: String, action: @escaping () -> Void) {
        self.title = title
        self.symbol = symbol
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.df(.footnote))
                .foregroundStyle(Color.accentColor)
                .underline(hovering)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .pointerStyle(.link)
        .onHover { hovering = $0 }
    }
}

/// Lo stato si cambia anche quando il preventivo è bloccato, come oggi.
struct StatusMenu<LabelContent: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(AppModel.self) private var app
    let model: QuoteEditorModel
    @ViewBuilder let label: LabelContent

    var body: some View {
        Menu {
            Picker("Stato", selection: Binding(get: { model.head.status }, set: { status in
                withAnimation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion)) { model.setStatus(status) }
            })) {
                ForEach(QuoteStatus.allCases) { status in
                    Label(status.label, systemImage: status.symbol).tag(status)
                }
            }
            .pickerStyle(.inline)
            .labelsHidden()
        } label: {
            label
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .disabled(app.store.isReadOnly)
        .accessibilityLabel("Stato: \(model.head.status.label)")
    }
}

// MARK: - Cliente

private struct ClientPicker: View {
    @Environment(AppModel.self) private var app
    let model: QuoteEditorModel
    @State private var isOpen = false

    var body: some View {
        let name = model.head.clientName
        if model.isReadOnly {
            TilePickerLabel(text: name ?? "Nessun cliente", isPlaceholder: name == nil, isReadOnly: true)
        } else {
            Button { isOpen = true } label: {
                TilePickerLabel(text: name ?? "Scegli il cliente", isPlaceholder: name == nil, isReadOnly: false)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Cliente: \(name ?? "nessuno")")
            .roundPopover(isPresented: $isOpen) {
                ClientList(current: name.map { ClientPick(id: model.head.clientID, name: $0) }) { picked in
                    isOpen = false
                    Task {
                        await Account.reporting {
                            var id: String?
                            if let picked { id = try await app.store.ensureClient(picked) }
                            let client = app.store.client(id)
                            model.perform("Cliente") {
                                $0.clientID = client?.id
                                $0.clientName = client?.name
                            }
                        }
                    }
                }
            }
        }
    }
}

/// Cerca tra i clienti o ne crea uno nuovo scrivendo il nome, come oggi.
/// La usano l'editor, il nuovo preventivo e la copia; `nil` = nessun cliente.
struct ClientList: View {
    @Environment(AppModel.self) private var app
    let current: ClientPick?
    var canClear = true
    let pick: (ClientPick?) -> Void
    @State private var search = ""
    @State private var highlighted = 0
    @FocusState private var searchFocused: Bool

    private enum Row: Hashable { case none, client(ClientPick), create(String) }

    private var needle: String { search.trimmingCharacters(in: .whitespaces) }

    private var rows: [Row] {
        var all = app.store.clients.map { ClientPick(id: $0.id, name: $0.name) }
        if let current, !all.contains(current) { all.append(current) }
        all.sort { $0.name.localizedCompare($1.name) == .orderedAscending }
        let matches = needle.isEmpty ? all : all.filter { $0.name.localizedStandardContains(needle) }
        let isNew = !needle.isEmpty && !all.contains { $0.name.localizedCaseInsensitiveCompare(needle) == .orderedSame }
        return (canClear && current != nil && needle.isEmpty ? [.none] : []) + matches.map(Row.client) + (isNew ? [.create(needle)] : [])
    }

    var body: some View {
        let rows = self.rows
        VStack(spacing: 0) {
            PopoverSearchField(prompt: "Cerca o crea un cliente", text: $search, isFocused: $searchFocused)
                .onKeyPress(.downArrow) { highlighted = min(highlighted + 1, max(rows.count - 1, 0)); return .handled }
                .onKeyPress(.upArrow) { highlighted = max(highlighted - 1, 0); return .handled }
                .onSubmit { if rows.indices.contains(highlighted) { choose(rows[highlighted]) } }
            Divider()
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 2) {
                        ForEach(Array(rows.enumerated()), id: \.element) { index, row in
                            PopoverRow(isHighlighted: index == highlighted) { choose(row) } onHover: { highlighted = index } label: { label(row) }
                                .id(row)
                        }
                    }
                }
                .contentMargins(8, for: .scrollContent)
                .frame(height: min(CGFloat(max(rows.count, 1)) * 36 + 14, 302))
                .clipped()
                .onChange(of: highlighted) { if rows.indices.contains(highlighted) { proxy.scrollTo(rows[highlighted]) } }
            }
        }
        .frame(width: 310)
        .onAppear {
            highlighted = current.flatMap { self.rows.firstIndex(of: .client($0)) } ?? 0
            searchFocused = true
        }
        .onChange(of: search) { highlighted = 0 }
    }

    @ViewBuilder
    private func label(_ row: Row) -> some View {
        switch row {
        case .none:
            Label("Nessun cliente", systemImage: "person.slash")
            Spacer(minLength: 0)
        case .client(let client):
            Text(client.name)
            Spacer(minLength: 8)
            if client == current { Image(systemName: "checkmark").fontWeight(.semibold) }
        case .create(let name):
            Label("Crea «\(name)»", systemImage: "plus")
            Spacer(minLength: 0)
        }
    }

    private func choose(_ row: Row) {
        switch row {
        case .none: pick(nil)
        case .client(let client): pick(client)
        case .create(let name): pick(ClientPick(name: name))
        }
    }
}

// MARK: - Validità

private struct ValidityPicker: View {
    let model: QuoteEditorModel
    @State private var isOpen = false

    var body: some View {
        let date = model.head.validUntil
        let text = date.map(Format.date) ?? "Non impostata"
        if model.isReadOnly {
            TilePickerLabel(text: text, isReadOnly: true)
        } else {
            Button { isOpen = true } label: { TilePickerLabel(text: text, isReadOnly: false) }
                .buttonStyle(.plain)
                .accessibilityLabel("Validità: \(text)")
                .roundPopover(isPresented: $isOpen) { calendar }
        }
    }

    private var calendar: some View {
        VStack(spacing: 12) {
            HStack(spacing: 8) {
                quick("30 giorni", days: 30)
                quick("60 giorni", days: 60)
                quick("90 giorni", days: 90)
            }
            DatePicker("Valido fino al", selection: Binding(
                get: { model.head.validUntil ?? .now },
                set: { date in model.perform("Validità") { $0.validUntil = date } }), displayedComponents: .date)
                .datePickerStyle(.graphical)
                .labelsHidden()
                .environment(\.locale, Locale(identifier: "it_IT"))
            if model.head.validUntil != nil {
                Button("Togli la validità", role: .destructive) {
                    model.perform("Validità") { $0.validUntil = nil }
                    isOpen = false
                }
                .buttonStyle(.glass)
            }
        }
        .padding(14)
    }

    private func quick(_ title: String, days: Int) -> some View {
        Button(title) {
            let date = Calendar.current.date(byAdding: .day, value: days, to: .now)
            model.perform("Validità") { $0.validUntil = date }
            isOpen = false
        }
        .buttonStyle(.glass)
    }
}

// MARK: - Pezzi delle tendine con ricerca

struct PopoverSearchField: View {
    let prompt: String
    @Binding var text: String
    let isFocused: FocusState<Bool>.Binding

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField(prompt, text: $text)
                .textFieldStyle(.plain)
                .focused(isFocused)
        }
        .font(.df(.body))
        // La lente sta sulla stessa linea del testo delle righe.
        .padding(.horizontal, 20)
        .frame(height: 46)
    }
}

/// Riga di una tendina: evidenziata come nei menu del Mac.
struct PopoverRow<LabelContent: View>: View {
    let isHighlighted: Bool
    let action: () -> Void
    let onHover: () -> Void
    @ViewBuilder let label: LabelContent

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) { label }
                .font(.df(.callout))
                .lineLimit(1)
                .foregroundStyle(isHighlighted ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
                // Il colore avvolge tutta la riga: lo spazio sta dentro, non fuori.
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .frame(minHeight: 34)
                .background(isHighlighted ? Color.accentColor : .clear, in: .rect(cornerRadius: 11))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { if $0 { onHover() } }
    }
}

// MARK: - Disposizioni

/// Colonne con pesi diversi, tutte alte uguali (l'indirizzo vuole più posto).
struct WeightedRow: Layout {
    let spacing: CGFloat
    let weights: [CGFloat]

    private func widths(_ total: CGFloat, _ count: Int) -> [CGFloat] {
        let used = Array(weights.prefix(count))
        let available = max(total - spacing * CGFloat(count - 1), 0)
        return used.map { available * $0 / used.reduce(0, +) }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let total = proposal.width ?? 800
        let height = zip(subviews, widths(total, subviews.count))
            .map { $0.sizeThatFits(.init(width: $1, height: nil)).height }.max() ?? 0
        return CGSize(width: total, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        for (view, width) in zip(subviews, widths(bounds.width, subviews.count)) {
            view.place(at: CGPoint(x: x, y: bounds.minY), proposal: .init(width: width, height: bounds.height))
            x += width + spacing
        }
    }
}

/// Due per riga, ogni riga alta quanto il suo riquadro più alto.
struct TwoByTwo: Layout {
    let spacing: CGFloat

    private func rowHeights(_ width: CGFloat, _ subviews: Subviews) -> [CGFloat] {
        stride(from: 0, to: subviews.count, by: 2).map { start in
            subviews[start..<min(start + 2, subviews.count)]
                .map { $0.sizeThatFits(.init(width: width, height: nil)).height }.max() ?? 0
        }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let total = proposal.width ?? 600
        let heights = rowHeights((total - spacing) / 2, subviews)
        return CGSize(width: total, height: heights.reduce(0, +) + spacing * CGFloat(max(heights.count - 1, 0)))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let width = (bounds.width - spacing) / 2
        var y = bounds.minY
        for (row, height) in rowHeights(width, subviews).enumerated() {
            for column in 0..<2 where row * 2 + column < subviews.count {
                subviews[row * 2 + column].place(at: CGPoint(x: bounds.minX + CGFloat(column) * (width + spacing), y: y),
                                                 proposal: .init(width: width, height: height))
            }
            y += height + spacing
        }
    }
}
