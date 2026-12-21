import SwiftUI

/// La pagina Preventivi (PROGETTO.md §7.3).
///
///     [Tutti 15] [Bozze 1] [Inviati 3] …        (Cliente ⌄) (Più recenti ⌄)   ← vetro, fissa in alto
///     Aperti di recente  ▢ ▢ ▢ ▢ ▢
///     Dicembre 2026
///     ▢ ▢ ▢
///     Novembre 2026
///     ▢ ▢
///                 ( 2 selezionati · Stato ⌄ · Duplica · PDF · 🗑 · ✕ )      ← vetro, compare con la selezione
///
/// Come nel Finder: clic seleziona, ⌘-clic aggiunge o toglie, ⇧-clic seleziona
/// un tratto, doppio clic o Invio apre, Esc toglie la selezione, ⌫ cestina
/// (con conferma). Il clic destro agisce su tutta la selezione.
struct QuotesScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var status: QuoteStatus?
    @State private var client: String?
    @AppStorage("quotes.sort") private var sort: QuoteSort = .recent
    @State private var selection: Set<String> = []
    @State private var anchor: String?
    @State private var trashRequest: Set<String>?
    @FocusState private var gridFocused: Bool

    private var groups: [QuoteGroup] {
        QuoteGroup.make(model.quotes, search: model.searchText, status: status, client: client, sort: sort)
    }

    private var isFiltering: Bool {
        status != nil || client != nil || !model.searchText.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        let groups = self.groups
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                if !isFiltering {
                    RecentQuotesStrip()
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }
                if groups.isEmpty {
                    emptyState
                } else {
                    grid(groups)
                }
            }
            .padding(.horizontal, 32)
            .padding(.top, 16)
            // Spazio per la barra d'azione, così l'ultima fila non resta sotto il vetro.
            .padding(.bottom, selection.isEmpty ? 40 : 100)
            .animation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion), value: isFiltering)
        }
        .scrollEdgeEffectStyle(.soft, for: .top)
        .safeAreaBar(edge: .top) {
            QuoteFilterBar(status: $status, client: $client, sort: $sort,
                           counts: counts, total: topLevelCount, clients: clients)
                .padding(.horizontal, 32)
                .padding(.vertical, 10)
        }
        .overlay(alignment: .bottom) {
            SelectionBar(ids: selection,
                         clear: { clearSelection() },
                         trash: { trashRequest = selection })
                .padding(.bottom, 20)
        }
        .focusable()
        .focusEffectDisabled()
        .focused($gridFocused)
        .onKeyPress(.escape) {
            guard !selection.isEmpty else { return .ignored }
            clearSelection()
            return .handled
        }
        .onKeyPress(.return) {
            guard selection.count == 1, let id = selection.first else { return .ignored }
            model.openQuote(id)
            return .handled
        }
        .onKeyPress(characters: ["a"]) { press in
            guard press.modifiers.contains(.command) else { return .ignored }
            withAnimation(Motion.resolve(Motion.glass, reduceMotion: reduceMotion)) {
                selection = Set(groups.map(\.id))
            }
            return .handled
        }
        .onDeleteCommand {
            if !selection.isEmpty { trashRequest = selection }
        }
        .onChange(of: status) { pruneSelection() }
        .onChange(of: client) { pruneSelection() }
        .onChange(of: model.searchText) { pruneSelection() }
        .onChange(of: model.quotes) { pruneSelection() }
        .alert(trashTitle, isPresented: trashBinding, presenting: trashRequest) { ids in
            Button("Sposta nel cestino", role: .destructive) {
                withAnimation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion)) {
                    model.moveToTrash(ids)
                    selection.subtract(ids)
                }
            }
            Button("Annulla", role: .cancel) {}
        } message: { ids in
            Text(trashMessage(ids))
        }
    }

    // MARK: Griglia

    private func grid(_ groups: [QuoteGroup]) -> some View {
        let sections = sections(of: groups)
        return VStack(alignment: .leading, spacing: 24) {
            ForEach(sections, id: \.title) { section in
                VStack(alignment: .leading, spacing: 10) {
                    if let title = section.title.nilIfEmpty {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(title)
                                .font(.df(.title3).weight(.semibold))
                            Text("\(section.groups.count)")
                                .font(.df(.title3).weight(.semibold))
                                .monospacedDigit()
                                .foregroundStyle(.tertiary)
                        }
                        .accessibilityAddTraits(.isHeader)
                    }
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 290, maximum: 420), spacing: Theme.cardSpacing)],
                              spacing: Theme.cardSpacing) {
                        ForEach(section.groups) { group in
                            card(group, in: groups)
                        }
                    }
                }
            }
        }
        .animation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion), value: groups.map(\.id))
    }

    private func card(_ group: QuoteGroup, in groups: [QuoteGroup]) -> some View {
        QuoteCard(quote: group.quote, extras: group.extras, isSelected: selection.contains(group.id))
            .onTapGesture { click(group.id, in: groups) }
            .contextMenu { contextMenu(for: group.id) }
            .transition(.scale(scale: 0.96).combined(with: .opacity))
            // Con VoiceOver «premi» seleziona o toglie, come nel Finder; aprire è un'azione a parte.
            .accessibilityAction { toggle(group.id) }
            .accessibilityAction(named: "Apri") { model.openQuote(group.id) }
    }

    /// Le stesse regole del Finder. Il doppio clic si riconosce dall'evento
    /// del Mac, così il clic singolo non deve aspettare.
    private func click(_ id: String, in groups: [QuoteGroup]) {
        gridFocused = true
        let flags = NSApp.currentEvent?.modifierFlags ?? []
        if (NSApp.currentEvent?.clickCount ?? 1) >= 2 {
            model.openQuote(id)
            return
        }
        withAnimation(Motion.resolve(Motion.glass, reduceMotion: reduceMotion)) {
            if flags.contains(.command) {
                if selection.contains(id) { selection.remove(id) } else { selection.insert(id) }
                anchor = id
            } else if flags.contains(.shift), let anchor,
                      let from = groups.firstIndex(where: { $0.id == anchor }),
                      let to = groups.firstIndex(where: { $0.id == id }) {
                selection.formUnion(groups[min(from, to)...max(from, to)].map(\.id))
            } else {
                selection = [id]
                anchor = id
            }
        }
    }

    private func toggle(_ id: String) {
        withAnimation(Motion.resolve(Motion.glass, reduceMotion: reduceMotion)) {
            if selection.contains(id) { selection.remove(id) } else { selection.insert(id) }
        }
        anchor = id
    }

    private func clearSelection() {
        withAnimation(Motion.resolve(Motion.glass, reduceMotion: reduceMotion)) { selection = [] }
        anchor = nil
    }

    private func pruneSelection() {
        let visible = Set(groups.map(\.id))
        if !selection.isSubset(of: visible) {
            withAnimation(Motion.resolve(Motion.glass, reduceMotion: reduceMotion)) { selection.formIntersection(visible) }
        }
    }

    // MARK: Clic destro

    /// Se il preventivo fa parte della selezione, il menu vale per tutti i selezionati.
    @ViewBuilder
    private func contextMenu(for id: String) -> some View {
        let targets = selection.contains(id) && selection.count > 1 ? selection : [id]
        let single = targets.count == 1
        if single {
            Button("Apri", systemImage: "arrow.up.forward.square") { model.openQuote(id) }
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
                    if let copy = model.duplicate(id) { selection = [copy]; anchor = copy }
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

    // MARK: Cestino

    private var trashBinding: Binding<Bool> {
        Binding(get: { trashRequest != nil }, set: { if !$0 { trashRequest = nil } })
    }

    private var trashTitle: String {
        guard let ids = trashRequest else { return "" }
        if ids.count == 1, let quote = model.quote(ids.first!) {
            return "Spostare «\(quote.title)» nel cestino?"
        }
        return "Spostare \(ids.count) preventivi nel cestino?"
    }

    private func trashMessage(_ ids: Set<String>) -> String {
        let extras = model.quotes.filter { $0.parentID.map(ids.contains) == true }.count
        let withExtras = extras > 0 ? " Insieme vanno nel cestino anche \(Format.count(extras, "lavoro extra", "lavori extra"))." : ""
        return "Si possono recuperare dal Cestino per 30 giorni.\(withExtras)"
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
                }
            } else {
                ContentUnavailableView.search(text: model.searchText)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 40)
    }
}

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}

// MARK: - Barra d'azione

/// La barra in vetro che sale dal basso quando si seleziona qualcosa. I
/// pulsanti sono pezzi di vetro nello stesso contenitore: «Apri» e «Duplica»
/// ci sono solo con un preventivo selezionato, e il vetro si allunga e si
/// accorcia invece di saltare.
private struct SelectionBar: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let ids: Set<String>
    let clear: () -> Void
    let trash: () -> Void
    @Namespace private var glass

    var body: some View {
        GlassEffectContainer(spacing: 10) {
            if !ids.isEmpty {
                HStack(spacing: 10) {
                    HStack(spacing: 14) {
                        Button(action: clear) {
                            Image(systemName: "xmark")
                                .font(.system(size: 11, weight: .bold))
                                .frame(width: 22, height: 22)
                                .contentShape(.circle)
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(.secondary)
                        .help("Togli la selezione (Esc)")
                        .accessibilityLabel("Togli la selezione")

                        Text(ids.count == 1 ? "1 selezionato" : "\(ids.count) selezionati")
                            .font(.df(.callout).weight(.semibold))
                            .monospacedDigit()
                            .contentTransition(.numericText(value: Double(ids.count)))

                        Text(Format.currency(total))
                            .font(.df(.callout))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                            .contentTransition(.numericText(value: total))
                    }
                    .padding(.leading, 10)
                    .padding(.trailing, 16)
                    .frame(height: 40)
                    .glassEffect(.regular, in: .capsule)
                    .glassEffectID("count", in: glass)

                    HStack(spacing: 2) {
                        if ids.count == 1, let id = ids.first {
                            barButton("Apri", "arrow.up.forward.square") { model.openQuote(id) }
                            barButton("Duplica", "plus.square.on.square") {
                                withAnimation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion)) { _ = model.duplicate(id) }
                            }
                        }
                        Menu {
                            ForEach(QuoteStatus.allCases) { status in
                                Button(status.label, systemImage: status.symbol) {
                                    withAnimation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion)) {
                                        model.setStatus(status, for: ids)
                                    }
                                }
                            }
                        } label: {
                            HStack(spacing: 5) {
                                Label("Stato", systemImage: "circle.dashed")
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundStyle(.secondary)
                            }
                            .font(.df(.callout).weight(.medium))
                        }
                        .menuStyle(.button)
                        .buttonStyle(.plain)
                        .menuIndicator(.hidden)
                        .padding(.horizontal, 10)
                        .fixedSize()
                        .help("Cambia lo stato dei selezionati")

                        barButton("PDF", "arrow.down.doc") {}
                    }
                    .padding(.horizontal, 6)
                    .frame(height: 40)
                    .glassEffect(.regular.interactive(), in: .capsule)
                    .glassEffectID("actions", in: glass)

                    Button(action: trash) {
                        Image(systemName: "trash")
                            .font(.system(size: 14, weight: .semibold))
                            .frame(width: 40, height: 40)
                            .contentShape(.circle)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.white)
                    .glassEffect(.regular.tint(.red).interactive(), in: .circle)
                    .glassEffectID("trash", in: glass)
                    .help("Sposta nel cestino (⌫)")
                    .accessibilityLabel("Sposta nel cestino")
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(Motion.resolve(Motion.glass, reduceMotion: reduceMotion), value: ids)
    }

    private var total: Double {
        model.quotes.filter { ids.contains($0.id) }.reduce(0) { $0 + $1.total }
    }

    private func barButton(_ title: String, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .font(.df(.callout).weight(.medium))
                .padding(.horizontal, 10)
                .frame(height: 40)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .fixedSize()
    }
}
