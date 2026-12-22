import SwiftUI

/// La pagina Preventivi (PROGETTO.md §7.3): l'elenco di sempre, una riga per
/// preventivo, con lo stile della nuova app.
///
///     [Tutti 15] [Bozze 1] [Inviati 3] …        (Cliente ⌄) (Più recenti ⌄)   ← vetro, fissa in alto
///     Aperti di recente  ▢ ▢ ▢ ▢ ▢
///     Dicembre 2026 · 8
///     ┌──────────────────────────────────────────────────────────────┐
///     │ ▣ P-2026-118  Ristrutturazione bagno…   Bozza  21 dic  18.450 € │
///     │ ▣ P-2026-117  Rifacimento facciata…    Inviato 19 dic  64.200 € │
///     └──────────────────────────────────────────────────────────────┘
///                 ( 2 selezionati · Stato ⌄ · PDF · 🗑 · ✕ )      ← vetro, compare con la selezione
///
/// È l'elenco vero del Mac (`List`): frecce, ⇧/⌘-clic, ⌘A, doppio clic o
/// Invio per aprire, ⌫ per cestinare (con conferma), Esc per togliere la
/// selezione. Il clic destro vale per tutta la selezione.
struct QuotesScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openWindow) private var openWindow
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var status: QuoteStatus?
    @State private var client: String?
    @AppStorage("quotes.sort") private var sort: QuoteSort = .recent
    @State private var list = QuoteListSelection()
    @State private var expanded: Set<String> = []
    @State private var trashRequest: Set<String>?
    @State private var width: CGFloat = 1000
    @FocusState private var listFocused: Bool

    private var groups: [QuoteGroup] {
        QuoteGroup.make(model.quotes, search: model.searchText, status: status, client: client, sort: sort)
    }

    private var selection: Set<String> { list.ids }

    private var isFiltering: Bool {
        status != nil || client != nil || !model.searchText.trimmingCharacters(in: .whitespaces).isEmpty
    }

    private var compact: Bool { width < QuoteRowMetrics.compactWidth + 64 }

    var body: some View {
        let groups = self.groups
        let sections = sections(of: groups)
        let order = sections.flatMap { entries(of: $0.groups) }.map(\.id)
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    if !isFiltering {
                        RecentQuotesStrip()
                            .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                    if groups.isEmpty {
                        emptyState
                    }
                    ForEach(sections, id: \.title) { section in
                        monthBlock(section, order: order)
                    }
                }
                .padding(.horizontal, Theme.pageMargin)
                .padding(.top, 14)
                // Spazio per la barra d'azione, così l'ultima riga non resta sotto il vetro.
                .padding(.bottom, selection.isEmpty ? 32 : 96)
                .animation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion), value: groups.map(\.id))
                .animation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion), value: expanded)
                .animation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion), value: isFiltering)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
                .pageEntrance()
            }
            .scrollEdgeEffectStyle(.soft, for: .top)
            .focusable()
            .focusEffectDisabled()
            .focused($listFocused)
            .modifier(QuoteListKeyboard(list: $list, order: order, scroll: proxy) { trashRequest = $0 })
        }
        .safeAreaBar(edge: .top) {
            QuoteFilterBar(status: $status, client: $client, sort: $sort,
                           counts: counts, total: topLevelCount, clients: clients,
                           newTitle: "Nuovo preventivo", newHelp: "Nuovo preventivo (⌘N)") { model.showNewQuote = true }
            .padding(.horizontal, Theme.pageMargin)
            .padding(.vertical, 10)
        }
        .overlay(alignment: .bottom) {
            SelectionBar(ids: selection,
                         clear: { clearSelection() },
                         trash: { trashRequest = selection })
                .padding(.bottom, 20)
        }
        .onChange(of: status) { pruneSelection() }
        .onChange(of: client) { pruneSelection() }
        .onChange(of: model.searchText) { pruneSelection() }
        .onChange(of: model.quotes) { pruneSelection() }
        .onChange(of: expanded) { pruneSelection() }
        .modifier(TrashQuotesAlert(request: $trashRequest))
    }

    // MARK: Un mese: titolo e riquadro con le righe

    private func monthBlock(_ section: MonthSection, order: [String]) -> some View {
        let entries = entries(of: section.groups)
        return VStack(alignment: .leading, spacing: 8) {
            if !section.title.isEmpty {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(section.title)
                        .font(.df(.title3).weight(.semibold))
                    Text("\(section.groups.count)")
                        .font(.df(.title3).weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(.tertiary)
                }
                .accessibilityAddTraits(.isHeader)
            }
            VStack(spacing: 0) {
                ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                    if index > 0 {
                        // Linea che parte dal titolo della riga, come negli elenchi dell'iPhone.
                        Divider().padding(.leading, entry.isChild ? 28 + 57 : 57).padding(.trailing, 12)
                            .opacity(selection.contains(entry.id) || selection.contains(entries[index - 1].id) ? 0 : 1)
                    }
                    row(entry, order: order)
                        .id(entry.id)
                        .transition(.opacity)
                }
            }
            .padding(4)
            .background(Theme.cardFill, in: .rect(cornerRadius: Theme.cardRadius))
            .overlay {
                RoundedRectangle(cornerRadius: Theme.cardRadius)
                    .strokeBorder(Theme.hairline, lineWidth: 0.5)
            }
        }
    }

    // MARK: Righe

    /// Una riga dell'elenco: un preventivo, oppure un suo lavoro extra aperto sotto.
    private struct Entry: Identifiable {
        let quote: QuoteSummary
        let extras: [QuoteSummary]
        let isChild: Bool
        var id: String { quote.id }
    }

    private func entries(of groups: [QuoteGroup]) -> [Entry] {
        groups.flatMap { group -> [Entry] in
            let main = Entry(quote: group.quote, extras: group.extras, isChild: false)
            guard expanded.contains(group.id) else { return [main] }
            return [main] + group.extras.map { Entry(quote: $0, extras: [], isChild: true) }
        }
    }

    private func row(_ entry: Entry, order: [String]) -> some View {
        let isSelected = selection.contains(entry.id)
        return RowShell(isSelected: isSelected) {
            if entry.isChild {
                QuoteListRow(quote: entry.quote, isSelected: isSelected, compact: compact)
                    .padding(.leading, 28)
                    .overlay(alignment: .leading) {
                        Image(systemName: "arrow.turn.down.right")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.tertiary)
                            .padding(.leading, 10)
                    }
            } else {
                QuoteListRow(quote: entry.quote, isSelected: isSelected, extrasCount: entry.extras.count,
                             extrasExpanded: expanded.contains(entry.id),
                             toggleExtras: { toggleExtras(entry.id) }, compact: compact)
            }
        }
        .onTapGesture { click(entry.id, in: order) }
        .contextMenu { contextMenu(for: entry.id) }
        // Con VoiceOver «premi» seleziona o toglie, come nel Finder; aprire è un'azione a parte.
        .accessibilityAction { toggle(entry.id) }
        .accessibilityAction(named: "Apri") { model.openQuote(entry.id) }
        .accessibilityActions {
            if !entry.extras.isEmpty {
                Button(expanded.contains(entry.id) ? "Nascondi lavori extra" : "Mostra lavori extra") {
                    toggleExtras(entry.id)
                }
            }
        }
    }

    private func toggleExtras(_ id: String) {
        if expanded.contains(id) { expanded.remove(id) } else { expanded.insert(id) }
    }

    /// Le stesse regole del Finder. Il doppio clic si riconosce dall'evento
    /// del Mac, così il clic singolo non deve aspettare.
    private func click(_ id: String, in order: [String]) {
        listFocused = true
        let event = NSApp.currentEvent
        if (event?.clickCount ?? 1) >= 2 {
            // ⌘ + doppio clic: in una scheda nuova, come nel Finder.
            if event?.modifierFlags.contains(.command) == true { openInNewTab(id) } else { model.openQuote(id) }
            return
        }
        withAnimation(Motion.resolve(Motion.snappy, reduceMotion: reduceMotion)) {
            list.click(id, in: order, flags: event?.modifierFlags ?? [])
        }
    }

    private func toggle(_ id: String) {
        withAnimation(Motion.resolve(Motion.snappy, reduceMotion: reduceMotion)) {
            list.toggle(id)
        }
    }

    private func clearSelection() {
        withAnimation(Motion.resolve(Motion.glass, reduceMotion: reduceMotion)) { list.clear() }
    }

    private func pruneSelection() {
        let groups = self.groups
        let visible = Set(groups.map(\.id))
            .union(groups.filter { expanded.contains($0.id) }.flatMap { $0.extras.map(\.id) })
        if !selection.isSubset(of: visible) {
            withAnimation(Motion.resolve(Motion.glass, reduceMotion: reduceMotion)) { list.keep(visible) }
        }
    }

    private func openInNewTab(_ id: String) {
        model.openQuote(id, inNewTab: true)
        openWindow(id: "main", value: id)
    }

    // MARK: Clic destro

    /// Se la riga fa parte della selezione, il menu vale per tutti i selezionati.
    @ViewBuilder
    private func contextMenu(for id: String) -> some View {
        let targets = selection.contains(id) && selection.count > 1 ? selection : [id]
        let single = targets.count == 1
        if single {
            Button("Apri", systemImage: "arrow.up.forward.square") { model.openQuote(id) }
            Button("Apri in una nuova scheda", systemImage: "plus.rectangle.on.rectangle") { openInNewTab(id) }
            Divider()
        }
        Menu("Cambia stato", systemImage: "circle.dashed") {
            ForEach(QuoteStatus.allCases) { status in
                Button(status.label, systemImage: status.symbol) {
                    withAnimation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion)) {
                        model.setStatus(status, for: targets)
                    }
                }
            }
        }
        if single {
            Button("Duplica", systemImage: "plus.square.on.square") {
                withAnimation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion)) {
                    if let copy = model.duplicate(id) { list.select(copy) }
                }
            }
            Button("Copia codice", systemImage: "doc.on.doc") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(model.quote(id)?.code ?? "", forType: .string)
            }
        }
        Button(single ? "Esporta PDF" : "Esporta \(targets.count) PDF", systemImage: "arrow.down.doc") {}
        Divider()
        Button(single ? "Sposta nel cestino" : "Sposta \(targets.count) nel cestino", systemImage: "trash", role: .destructive) {
            trashRequest = targets
        }
    }

    // MARK: Gruppi per mese

    private struct MonthSection { let title: String; let groups: [QuoteGroup] }

    /// Con gli ordinamenti per data i preventivi si dividono per mese, come
    /// nelle Foto; con gli altri è una griglia unica.
    private func sections(of groups: [QuoteGroup]) -> [MonthSection] {
        let date: (QuoteSummary) -> Date
        switch sort {
        case .recent, .oldest: date = \.createdAt
        case .updated: date = \.updatedAt
        default: return [MonthSection(title: "", groups: groups)]
        }
        var result: [MonthSection] = []
        for group in groups {
            let title = date(group.quote).formatted(.dateTime.month(.wide).year().locale(Locale(identifier: "it_IT")))
                .capitalized(with: Locale(identifier: "it_IT"))
            if result.last?.title == title {
                result[result.count - 1] = MonthSection(title: title, groups: result[result.count - 1].groups + [group])
            } else {
                result.append(MonthSection(title: title, groups: [group]))
            }
        }
        return result
    }

    // MARK: Contatori per i filtri

    private var topLevel: [QuoteSummary] {
        QuoteGroup.make(model.quotes, search: model.searchText, status: nil, client: client, sort: sort).map(\.quote)
    }
    private var topLevelCount: Int { topLevel.count }
    private var counts: [QuoteStatus: Int] { Dictionary(grouping: topLevel, by: \.status).mapValues(\.count) }
    private var clients: [String] {
        Set(model.quotes.compactMap(\.clientName)).sorted { $0.localizedCompare($1) == .orderedAscending }
    }

    // MARK: Niente da mostrare

    private var emptyState: some View {
        Group {
            if model.searchText.trimmingCharacters(in: .whitespaces).isEmpty {
                ContentUnavailableView {
                    Label("Nessun preventivo", systemImage: "doc.text.magnifyingglass")
                } description: {
                    Text("Nessun preventivo con questi filtri.")
                } actions: {
                    Button("Togli i filtri") {
                        withAnimation(Motion.resolve(Motion.glass, reduceMotion: reduceMotion)) { status = nil; client = nil }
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
