import SwiftUI

/// Un preventivo con i suoi lavori extra.
struct ExtraGroup: Identifiable {
    let main: QuoteSummary
    /// Quelli da mostrare: con un filtro sullo stato, solo quelli in quello stato.
    let extras: [QuoteSummary]
    let isPartial: Bool
    var id: String { main.id }
    var total: Double { extras.reduce(0) { $0 + $1.total } }

    /// Solo i preventivi che hanno extra. La ricerca guarda sia il preventivo sia
    /// i suoi extra, e mostra il gruppo intero.
    static func make(_ quotes: [QuoteSummary], search: String, status: QuoteStatus?,
                     client: String?, sort: QuoteSort) -> [ExtraGroup] {
        let byParent = Dictionary(grouping: quotes.filter { $0.isExtra && $0.parentID != nil }) { $0.parentID! }
        let needle = search.trimmingCharacters(in: .whitespaces)

        func matches(_ q: QuoteSummary) -> Bool {
            needle.isEmpty || q.title.localizedStandardContains(needle) || q.code.localizedStandardContains(needle)
                || (q.clientName?.localizedStandardContains(needle) ?? false)
        }

        let groups = quotes.compactMap { main -> ExtraGroup? in
            guard !main.isExtra, let all = byParent[main.id] else { return nil }
            if let client, main.clientName != client { return nil }
            guard ([main] + all).contains(where: matches) else { return nil }
            let shown = all.filter { status == nil || $0.status == status }.sorted { $0.createdAt < $1.createdAt }
            return shown.isEmpty ? nil : ExtraGroup(main: main, extras: shown, isPartial: shown.count < all.count)
        }
        return groups.sorted { areInOrder($0, $1, sort) }
    }

    /// Date e importo sono quelli degli extra; codice e cliente quelli del preventivo.
    private static func areInOrder(_ a: ExtraGroup, _ b: ExtraGroup, _ sort: QuoteSort) -> Bool {
        func latest(_ group: ExtraGroup, _ date: KeyPath<QuoteSummary, Date>) -> Date {
            group.extras.map { $0[keyPath: date] }.max() ?? .distantPast
        }
        switch sort {
        case .recent: return latest(a, \.createdAt) > latest(b, \.createdAt)
        case .updated: return latest(a, \.updatedAt) > latest(b, \.updatedAt)
        case .oldest: return latest(a, \.createdAt) < latest(b, \.createdAt)
        case .value: return a.total > b.total
        case .code, .client: return sort.areInOrder(a.main, b.main)
        }
    }
}

/// La pagina Lavori extra (PROGETTO.md §7.5), come oggi: un riquadro per ogni
/// preventivo che ha lavori extra, con sotto i suoi extra e il loro totale.
///
///     [Tutti 5] [Bozze 1] …          (Cliente ⌄) (Più recenti ⌄) (＋ Nuovo lavoro extra)
///     ┌──────────────────────────────────────────────────────────────┐
///     │ ▣ P-2026-116  Cucina open space…     Accettato  18 dic  27.890 € │
///     │ ┌ ↳ ▣ …-E1  Punti luce aggiuntivi    Bozza      21 dic   1.240 € ┐│  ← fondo arancio leggero
///     │ │ ↳ ▣ …-E2  Nicchia in cartongesso   Inviato    22 dic     860 € ││
///     │ └   ＋ Aggiungi un altro extra              Totale extra 2.100 € ┘│
///     └──────────────────────────────────────────────────────────────┘
///
/// Righe, selezione, tastiera e cestino sono gli stessi della pagina Preventivi.
struct ExtrasScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openWindow) private var openWindow
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var status: QuoteStatus?
    @State private var client: String?
    @AppStorage("extras.sort") private var sort: QuoteSort = .recent
    @State private var list = QuoteListSelection()
    @State private var trashRequest: Set<String>?
    @State private var width: CGFloat = 1000
    @FocusState private var listFocused: Bool

    private var groups: [ExtraGroup] {
        ExtraGroup.make(model.quotes, search: model.searchText, status: status, client: client, sort: sort)
    }

    private var hasExtras: Bool { model.quotes.contains(where: \.isExtra) }
    private var compact: Bool { width < QuoteRowMetrics.compactWidth + 64 }

    var body: some View {
        let groups = self.groups
        let order = groups.flatMap { [$0.main.id] + $0.extras.map(\.id) }
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if groups.isEmpty { emptyState }
                    ForEach(groups) { group in
                        card(group, order: order)
                            .transition(.opacity)
                    }
                }
                .padding(.horizontal, Theme.pageMargin)
                .padding(.top, 14)
                .padding(.bottom, list.ids.isEmpty ? 32 : 96)
                .animation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion), value: order)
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
            if hasExtras {
                HStack(spacing: 8) {
                    QuoteFilterBar(status: $status, client: $client, sort: $sort,
                                   counts: counts, total: counts.values.reduce(0, +), clients: clients)
                    Button("Nuovo lavoro extra", systemImage: "plus") { model.showNewExtra = true }
                        .buttonStyle(.glassProminent)
                        .font(.df(.callout).weight(.medium))
                        .fixedSize()
                        .help("Aggiungi lavorazioni a un preventivo (⇧⌘N)")
                }
                .padding(.horizontal, Theme.pageMargin)
                .padding(.vertical, 10)
            }
        }
        .overlay(alignment: .bottom) {
            SelectionBar(ids: list.ids, canDuplicate: false,
                         clear: { withAnimation(Motion.resolve(Motion.glass, reduceMotion: reduceMotion)) { list.clear() } },
                         trash: { trashRequest = list.ids })
                .padding(.bottom, 20)
        }
        .onChange(of: order) { _, order in
            guard !list.ids.isSubset(of: order) else { return }
            withAnimation(Motion.resolve(Motion.glass, reduceMotion: reduceMotion)) { list.keep(Set(order)) }
        }
        .modifier(TrashQuotesAlert(request: $trashRequest))
    }

    // MARK: Un preventivo e i suoi extra

    private func card(_ group: ExtraGroup, order: [String]) -> some View {
        VStack(spacing: 4) {
            row(group.main, order: order)
            VStack(spacing: 0) {
                ForEach(Array(group.extras.enumerated()), id: \.element.id) { index, extra in
                    row(extra, order: order)
                        .transition(.opacity)
                    // Accanto a una riga selezionata la linea sparisce, come in Preventivi.
                    let next = index + 1 < group.extras.count ? group.extras[index + 1].id : ""
                    Divider().padding(.leading, Self.indent + 57).padding(.trailing, 12)
                        .opacity(list.ids.contains(extra.id) || list.ids.contains(next) ? 0 : 1)
                }
                footer(group)
            }
            // Concentrico al riquadro: 14 meno i 4 del bordo.
            .background(Color.orange.opacity(0.07), in: .rect(cornerRadius: Theme.cardRadius - 4))
        }
        .padding(4)
        .background(Theme.cardFill, in: .rect(cornerRadius: Theme.cardRadius))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.cardRadius)
                .strokeBorder(Theme.hairline, lineWidth: 0.5)
        }
    }

    private static let indent: CGFloat = 28

    private func row(_ quote: QuoteSummary, order: [String]) -> some View {
        let isSelected = list.ids.contains(quote.id)
        return RowShell(isSelected: isSelected) {
            QuoteListRow(quote: quote, isSelected: isSelected, compact: compact, nested: quote.isExtra)
                .padding(.leading, quote.isExtra ? Self.indent : 0)
                .overlay(alignment: .leading) {
                    if quote.isExtra {
                        Image(systemName: "arrow.turn.down.right")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.tertiary)
                            .padding(.leading, 10)
                            .accessibilityHidden(true)
                    }
                }
        }
        // Sotto l'azzurro della selezione niente arancio: insieme diventano un viola spento.
        .background(Theme.cardFill.opacity(isSelected ? 1 : 0), in: .rect(cornerRadius: 10))
        .id(quote.id)
        .onTapGesture { click(quote.id, in: order) }
        .contextMenu { contextMenu(for: quote) }
        .accessibilityAction { withAnimation(Motion.snappy) { list.toggle(quote.id) } }
        .accessibilityAction(named: "Apri") { model.openQuote(quote.id) }
    }

    /// «Aggiungi un altro extra» in colonna con i titoli, il totale in colonna con gli importi.
    private func footer(_ group: ExtraGroup) -> some View {
        HStack(spacing: 12) {
            Button { model.openNewExtra(of: group.main.id) } label: {
                HStack(spacing: 12) {
                    Image(systemName: "plus")
                        .font(.system(size: 13, weight: .semibold))
                        .frame(width: QuoteRowMetrics.icon)
                    Text("Aggiungi un altro extra")
                        .font(.df(.callout).weight(.medium))
                }
                .foregroundStyle(Theme.extraInk)
                .frame(height: 38)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .help("Nuovo lavoro extra di \(group.main.code)")
            Spacer(minLength: 8)
            Text(group.isPartial ? "Totale di quelli mostrati" : "Totale extra")
                .font(.df(.callout))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Text(Format.currency(group.total))
                .font(.df(.body).weight(.bold))
                .monospacedDigit()
                .lineLimit(1)
                .contentTransition(.numericText(value: group.total))
                .frame(minWidth: QuoteRowMetrics.total, alignment: .trailing)
        }
        .padding(.leading, Self.indent + 7)
        .padding(.trailing, 7)
        .accessibilityElement(children: .contain)
    }

    private func click(_ id: String, in order: [String]) {
        listFocused = true
        let event = NSApp.currentEvent
        if (event?.clickCount ?? 1) >= 2 {
            if event?.modifierFlags.contains(.command) == true { openInNewTab(id) } else { model.openQuote(id) }
            return
        }
        withAnimation(Motion.resolve(Motion.snappy, reduceMotion: reduceMotion)) {
            list.click(id, in: order, flags: event?.modifierFlags ?? [])
        }
    }

    private func openInNewTab(_ id: String) {
        model.openQuote(id, inNewTab: true)
        openWindow(id: "main", value: id)
    }

    // MARK: Clic destro

    @ViewBuilder
    private func contextMenu(for quote: QuoteSummary) -> some View {
        let targets = list.ids.contains(quote.id) && list.ids.count > 1 ? list.ids : [quote.id]
        let single = targets.count == 1
        if single {
            Button("Apri", systemImage: "arrow.up.forward.square") { model.openQuote(quote.id) }
            Button("Apri in una nuova scheda", systemImage: "plus.rectangle.on.rectangle") { openInNewTab(quote.id) }
            Button("Aggiungi un altro extra", systemImage: "doc.badge.plus") { model.openNewExtra(of: quote.id) }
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
            Button("Copia codice", systemImage: "doc.on.doc") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(quote.code, forType: .string)
            }
        }
        Button(single ? "Esporta PDF" : "Esporta \(targets.count) PDF", systemImage: "arrow.down.doc") {}
        Divider()
        Button(single ? "Sposta nel cestino" : "Sposta \(targets.count) nel cestino", systemImage: "trash", role: .destructive) {
            trashRequest = targets
        }
    }

    // MARK: Contatori per i filtri

    /// Quanti extra per stato, con la ricerca e il cliente già applicati.
    private var counts: [QuoteStatus: Int] {
        let extras = ExtraGroup.make(model.quotes, search: model.searchText, status: nil, client: client, sort: sort)
            .flatMap(\.extras)
        return Dictionary(grouping: extras, by: \.status).mapValues(\.count)
    }

    private var clients: [String] {
        Set(model.quotes.filter(\.isExtra).compactMap(\.clientName)).sorted { $0.localizedCompare($1) == .orderedAscending }
    }

    // MARK: Niente da mostrare

    private var emptyState: some View {
        Group {
            if !hasExtras {
                ContentUnavailableView {
                    Label("Nessun lavoro extra", systemImage: "doc.badge.plus")
                } description: {
                    Text("Quando un cliente chiede lavorazioni in più rispetto al preventivo, crea un lavoro extra: avrà le stesse intestazioni e un prezzo separato.")
                } actions: {
                    Button("Nuovo lavoro extra", systemImage: "plus") { model.showNewExtra = true }
                        .buttonStyle(.glassProminent)
                }
            } else if model.searchText.trimmingCharacters(in: .whitespaces).isEmpty {
                ContentUnavailableView {
                    Label("Nessun lavoro extra", systemImage: "doc.text.magnifyingglass")
                } description: {
                    Text("Nessun lavoro extra con questi filtri.")
                } actions: {
                    Button("Togli i filtri") {
                        withAnimation(Motion.resolve(Motion.glass, reduceMotion: reduceMotion)) { status = nil; client = nil }
                    }
                }
            } else {
                ContentUnavailableView.search(text: model.searchText)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 40)
    }
}
