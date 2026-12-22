import SwiftUI

/// Cosa chiede il menu Strumenti alla pagina Listino.
enum PriceTask { case tidy, ask }

/// La pagina Listino (PROGETTO.md §7.8), disposta come oggi: un catalogo a tutta
/// larghezza, categoria › sottocategoria › voce. Un clic apre la voce in un foglio.
///
///     [Attive 48] [Fissate 4] [Mai usate 2] [Disattivate 1] [Tutte 49]   (Categoria ⌄) (…) (＋ Nuova voce)
///     ✦ Riordino automatico   Ultimo 14 ore fa · 2 unite · Dettagli      (12 mesi ⌄) (Riordina ora)
///     ( ◉ Chiedi all'IA: posa piastrelle, cappotto…                                        Cerca )
///     PAV  Pavimenti 6                                                                          ⌄
///     ┌ GRES E CERAMICA ─────────────────────────────────────────────────────────────────────────┐
///     │ PAV.02.01   Posa di gres porcellanato…  ⚲                                  45,00 €    ⋯  │
///     │             12 preventivi · 3 giorni fa                                        /mq        │
struct PricesScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    enum Filter: String, CaseIterable {
        case active = "Attive", pinned = "Fissate", unused = "Mai usate", inactive = "Disattivate", all = "Tutte"

        func includes(_ item: PriceItem) -> Bool {
            switch self {
            case .active: item.isActive
            case .pinned: item.isPinned
            case .unused: item.isUnused
            case .inactive: !item.isActive
            case .all: true
            }
        }
    }

    @State private var filter = Filter.active
    @State private var category: String?
    @State private var list = QuoteListSelection()
    @State private var deleteRequest: String?
    @State private var isTidying = false
    @FocusState private var listFocused: Bool
    @Namespace private var glass

    private static let top = "in cima"
    private var search: String { model.searchText.trimmingCharacters(in: .whitespaces) }

    var body: some View {
        @Bindable var model = model
        let found = model.store.prices.filter { (category == nil || $0.category == category) && $0.matches(search) }
        let lines = CatalogLine.make(found.filter(filter.includes), collapsed: search.isEmpty ? model.collapsedPrices : [])
        let order = lines.compactMap(\.item?.id)
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    // Mentre si cerca restano solo i risultati.
                    if search.isEmpty, !model.store.prices.isEmpty {
                        PriceTidyStrip(isTidying: isTidying, tidy: tidy)
                        PriceAskBar().padding(.top, 14)
                    }
                    if lines.isEmpty { emptyState } else { catalog(lines) }
                }
                .padding(.horizontal, Theme.pageMargin)
                .padding(.top, 10)
                .padding(.bottom, 32)
                .pageEntrance()
                .id(Self.top)
            }
            .scrollEdgeEffectStyle(.soft, for: .top)
            .focusable()
            .focusEffectDisabled()
            .focused($listFocused)
            .onKeyPress(.upArrow, phases: [.down, .repeat]) { _ in move(-1, in: order, proxy) }
            .onKeyPress(.downArrow, phases: [.down, .repeat]) { _ in move(1, in: order, proxy) }
            .onKeyPress(.return) {
                guard let id = list.ids.first else { return .ignored }
                model.priceSheet = .edit(id)
                return .handled
            }
            .onKeyPress(.escape) {
                guard !list.ids.isEmpty else { return .ignored }
                highlight(nil)
                return .handled
            }
            .onKeyPress(keys: [.delete, .deleteForward, "\u{7F}"]) { _ in
                guard model.isAdmin, let id = list.ids.first else { return .ignored }
                deleteRequest = id
                return .handled
            }
            .onChange(of: model.savedPrice) { _, id in
                guard let id else { return }
                model.savedPrice = nil
                reveal(id, proxy)
            }
            .onChange(of: model.priceTask, initial: true) { _, task in
                guard let task else { return }
                withAnimation(smooth) { proxy.scrollTo(Self.top, anchor: .top) }
                // Il cursore nella ricerca lo mette `PriceAskBar`.
                guard task == .tidy else { return }
                model.priceTask = nil
                tidy()
            }
        }
        .safeAreaBar(edge: .top) {
            if !model.store.prices.isEmpty {
                bar(found)
                    .padding(.horizontal, Theme.pageMargin)
                    .padding(.vertical, 10)
            }
        }
        .onChange(of: order) { _, order in list.keep(Set(order)) }
        // Le frecce funzionano subito, senza dover prima cliccare una voce.
        .onAppear { if model.priceTask != .ask { listFocused = true } }
        .onChange(of: filter) { listFocused = true }
        .onChange(of: model.priceSheet == nil) { _, closed in if closed { listFocused = true } }
        .modifier(DeletePriceAlert(request: $deleteRequest) { id in
            withAnimation(smooth) {
                model.store.deletePrices([id])
                model.priceMessage = "Voce eliminata"
            }
        })
        .toast($model.priceMessage)
    }

    private var smooth: Animation { Motion.resolve(Motion.smooth, reduceMotion: reduceMotion) }

    // MARK: Barra

    private func bar(_ found: [PriceItem]) -> some View {
        ViewThatFits(in: .horizontal) {
            barRow(found, compact: false)
            barRow(found, compact: true)
        }
    }

    private func barRow(_ found: [PriceItem], compact: Bool) -> some View {
        @Bindable var model = model
        return HStack(spacing: 12) {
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
                    Picker("Categoria", selection: $category.animation(smooth)) {
                        Text("Tutte le categorie").tag(String?.none)
                        Divider()
                        ForEach(PriceCategory.all.filter { item in model.store.prices.contains { $0.category == item.name } }) {
                            Text($0.name).tag(Optional($0.name))
                        }
                    }
                    .pickerStyle(.inline)
                } label: {
                    Label(category ?? "Categoria", systemImage: category == nil ? "square.grid.2x2" : "square.grid.2x2.fill")
                        .labelStyle(compact ? AnyLabelStyle(.iconOnly) : AnyLabelStyle(.titleAndIcon))
                        .lineLimit(1)
                }
                .menuStyle(.button)
                .buttonStyle(.glass)
                .fixedSize()
                .help(category.map { "Solo «\($0)»" } ?? "Mostra una sola categoria")

                Menu {
                    Button("Importa voci…", systemImage: "square.and.arrow.down") { model.priceSheet = .importFile }
                    Button("Esporta il listino…", systemImage: "square.and.arrow.up", action: export)
                    Divider()
                    Button("Chiudi tutte le categorie", systemImage: "rectangle.compress.vertical") {
                        withAnimation(smooth) { model.collapsedPrices = Set(PriceCategory.all.map(\.name)) }
                    }
                    Button("Apri tutte le categorie", systemImage: "rectangle.expand.vertical") {
                        withAnimation(smooth) { model.collapsedPrices = [] }
                    }
                } label: {
                    Label("Altro", systemImage: "ellipsis").labelStyle(.iconOnly).frame(height: 17)
                }
                .menuStyle(.button)
                .menuIndicator(.hidden)
                .buttonStyle(.glass)
                .fixedSize()
                .help("Importa, esporta, apri e chiudi le categorie")

                Button("Nuova voce", systemImage: "plus") { model.priceSheet = .new(category: category) }
                    .buttonStyle(.glassProminent)
                    .fixedSize()
            }
            .barControls()
        }
    }

    // MARK: Catalogo

    private func catalog(_ lines: [CatalogLine]) -> some View {
        LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(lines) { line in
                Group {
                    switch line {
                    case .category(let category, let count, let isOpen):
                        CategoryHeader(category: category, count: count, isOpen: isOpen, canCollapse: search.isEmpty) {
                            withAnimation(smooth) { toggle(category.name) }
                        }
                    case .subcategory(let name, _, let isFirst):
                        SubcategoryHeader(name: name)
                            .modifier(CardSlice(isFirst: isFirst, isLast: false))
                    case .item(let item, let place):
                        row(item, place)
                    }
                }
                .transition(.opacity)
            }
        }
        .animation(smooth, value: lines.map(\.id))
    }

    private func row(_ item: PriceItem, _ place: CatalogLine.Place) -> some View {
        let isSelected = list.ids.contains(item.id)
        return RowShell(isSelected: isSelected) {
            PriceRow(item: item) { menu(item) }
        }
        .onTapGesture { open(item.id) }
        .contextMenu { menu(item) }
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityHint("Apre la voce")
        .accessibilityAction { open(item.id) }
        .padding(.horizontal, 4)
        .padding(.top, place.isFirst ? 4 : 0)
        .padding(.bottom, place.isLast ? 4 : 0)
        .overlay(alignment: .top) {
            if place.hasDivider { Divider().padding(.leading, PriceRowMetrics.textInset).padding(.trailing, 16) }
        }
        .modifier(CardSlice(isFirst: place.isFirst, isLast: place.isLast))
    }

    @ViewBuilder
    private func menu(_ item: PriceItem) -> some View {
        Button("Modifica…", systemImage: "pencil") { open(item.id) }
        Button(item.isPinned ? "Non fissare" : "Fissa (mai eliminare)", systemImage: item.isPinned ? "pin.slash" : "pin") {
            withAnimation(smooth) { model.store.updatePrice(item.id) { $0.isPinned.toggle() } }
        }
        Button(item.isActive ? "Disattiva" : "Riattiva", systemImage: "power") {
            withAnimation(smooth) {
                model.store.updatePrice(item.id) { $0.isActive.toggle() }
                model.priceMessage = item.isActive ? "Voce disattivata: non si trova più dai preventivi" : "Voce riattivata"
            }
        }
        if model.isAdmin {
            Divider()
            Button("Elimina…", systemImage: "trash", role: .destructive) { deleteRequest = item.id }
        }
    }

    private func toggle(_ name: String) {
        if model.collapsedPrices.remove(name) == nil { model.collapsedPrices.insert(name) }
    }

    private func open(_ id: String) {
        listFocused = true
        highlight(id)
        model.priceSheet = .edit(id)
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

    /// Una voce appena salvata si vede sempre: se un filtro la nasconde, si toglie.
    private func reveal(_ id: String, _ proxy: ScrollViewProxy) {
        guard let item = model.store.price(id) else { return }
        if !filter.includes(item) { filter = item.isActive ? .active : .all }
        if let category, category != item.category { self.category = nil }
        if !item.matches(search) { model.searchText = "" }
        model.collapsedPrices.remove(item.category)
        Task {
            // Un giro dopo: la riga deve essere già nell'elenco.
            withAnimation(smooth) {
                list.select(id)
                proxy.scrollTo(id, anchor: .center)
            }
        }
    }

    // MARK: Azioni

    private func tidy() {
        guard !isTidying else { return }
        withAnimation(smooth) { isTidying = true }
        Task {
            // Il tempo che ci mette il server a rileggere il catalogo.
            try? await Task.sleep(for: .seconds(1.6))
            withAnimation(smooth) {
                let report = model.store.tidyPrices()
                isTidying = false
                model.priceMessage = "Listino riordinato: \(report.summary)"
                if report.hasDetails { model.priceSheet = .report }
            }
        }
    }

    private func export() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "listino-prezzi.csv"
        panel.allowedContentTypes = [.commaSeparatedText]
        panel.message = "Nel prototipo il listino esce in CSV. Nell'app vera sarà il file Excel di oggi, identico."
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try Data(PriceFile.csv(model.store.prices).utf8).write(to: url)
            withAnimation(smooth) { model.priceMessage = "Listino esportato" }
        } catch {
            withAnimation(smooth) { model.priceMessage = "Non riesco a salvare il file qui" }
        }
    }

    // MARK: Niente da mostrare

    private var emptyState: some View {
        Group {
            if model.store.prices.isEmpty {
                ContentUnavailableView {
                    Label("Il listino è vuoto", systemImage: "list.bullet.rectangle")
                } description: {
                    Text("Aggiungi la prima voce, o importa quelle che hai già in un file.")
                } actions: {
                    Button("Nuova voce", systemImage: "plus") { model.priceSheet = .new(category: nil) }
                        .buttonStyle(.glassProminent)
                    Button("Importa voci…") { model.priceSheet = .importFile }
                        .buttonStyle(.glass)
                }
            } else if search.isEmpty {
                ContentUnavailableView {
                    Label("Nessuna voce", systemImage: "list.bullet.rectangle")
                } description: {
                    Text(category.map { "Nessuna voce con questo filtro in «\($0)»." } ?? "Nessuna voce con questo filtro.")
                } actions: {
                    Button("Mostra le attive") {
                        withAnimation(Motion.resolve(Motion.glass, reduceMotion: reduceMotion)) { (filter, category) = (.active, nil) }
                    }
                    .buttonStyle(.glass)
                }
            } else {
                ContentUnavailableView {
                    Label("Nessuna voce per «\(search)»", systemImage: "magnifyingglass")
                } description: {
                    Text("L'IA può cercare anche nei preventivi passati.")
                } actions: {
                    Button("Chiedi all'IA", systemImage: "sparkles") {
                        let question = search
                        withAnimation(smooth) {
                            model.searchText = ""
                            model.ask(question)
                        }
                    }
                    .buttonStyle(.glass)
                }
            }
        }
        .controlSize(.large)
        .frame(maxWidth: .infinity)
        .padding(.top, 40)
    }
}

// MARK: - Righe del catalogo

/// Il catalogo in fila, una riga per volta: così si disegnano solo quelle sullo
/// schermo, anche con centinaia di voci.
enum CatalogLine: Identifiable {
    struct Place: Equatable {
        /// Prima e ultima del riquadro della categoria.
        let isFirst, isLast, hasDivider: Bool
    }

    case category(PriceCategory, count: Int, isOpen: Bool)
    case subcategory(String, category: String, isFirst: Bool)
    case item(PriceItem, Place)

    var id: String {
        switch self {
        case .category(let category, _, _): category.prefix
        case .subcategory(let name, let category, _): "\(category)›\(name)"
        case .item(let item, _): item.id
        }
    }

    var item: PriceItem? { if case .item(let item, _) = self { item } else { nil } }

    /// `items` è già nell'ordine del catalogo.
    static func make(_ items: [PriceItem], collapsed: Set<String>) -> [CatalogLine] {
        let groups = Dictionary(grouping: items, by: \.category)
        return PriceCategory.all.flatMap { category -> [CatalogLine] in
            guard let items = groups[category.name] else { return [] }
            let isOpen = !collapsed.contains(category.name)
            var lines = [CatalogLine.category(category, count: items.count, isOpen: isOpen)]
            guard isOpen else { return lines }
            let hasHeaders = items.contains { $0.subcategory != nil }
            for (index, item) in items.enumerated() {
                let startsGroup = hasHeaders && (index == 0 || items[index - 1].subcategory != item.subcategory)
                if startsGroup {
                    lines.append(.subcategory(item.subcategory ?? "Altre voci", category: category.prefix, isFirst: index == 0))
                }
                lines.append(.item(item, Place(isFirst: index == 0 && !startsGroup, isLast: index == items.count - 1,
                                               hasDivider: index > 0 && !startsGroup)))
            }
            return lines
        }
    }
}

private struct CategoryHeader: View {
    let category: PriceCategory
    let count: Int
    let isOpen: Bool
    let canCollapse: Bool
    let toggle: () -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let ink = scheme == .dark ? Color(hex: 0x9DB8FF) : .accentColor
        Button(action: toggle) {
            HStack(spacing: 10) {
                Text(category.prefix)
                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                    .foregroundStyle(ink)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(ink.opacity(scheme == .dark ? 0.18 : 0.11), in: .capsule)
                Text(category.name).font(.df(.headline))
                Text("\(count)").font(.df(.callout)).monospacedDigit().foregroundStyle(.secondary)
                    .contentTransition(.numericText(value: Double(count)))
                Spacer(minLength: 8)
                if canCollapse {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .rotationEffect(.degrees(isOpen ? 0 : -90))
                        .padding(.trailing, 14)
                }
            }
            .padding(.horizontal, 4)
            .frame(height: 30)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .allowsHitTesting(canCollapse)
        .padding(.top, 20)
        .padding(.bottom, 6)
        .accessibilityLabel("\(category.name), \(Format.count(count, "voce", "voci"))")
        .accessibilityValue(isOpen ? "aperta" : "chiusa")
        .accessibilityAddTraits(.isHeader)
    }
}

private struct SubcategoryHeader: View {
    let name: String

    var body: some View {
        Text(name)
            .font(.df(.footnote).weight(.semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: 30)
            .background(.primary.opacity(0.035))
            .accessibilityAddTraits(.isHeader)
    }
}

private enum PriceRowMetrics {
    static let code: CGFloat = 78
    /// Da qui parte il testo, e la linea tra le righe.
    static let textInset: CGFloat = 4 + 12 + code + 12
}

/// Codice, descrizione con l'uso reale, prezzo e unità, azioni.
struct PriceRow<MenuContent: View>: View {
    let item: PriceItem
    @ViewBuilder let menu: () -> MenuContent
    @State private var hovering = false

    var body: some View {
        HStack(spacing: 12) {
            Text(item.code)
                .font(.system(size: 12.5, design: .monospaced))
                .foregroundStyle(.secondary)
                .frame(width: PriceRowMetrics.code, alignment: .leading)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(item.description).font(.df(.body).weight(.medium)).lineLimit(1).help(item.description)
                    if item.isPinned {
                        Image(systemName: "pin.fill").font(.system(size: 11)).foregroundStyle(Color.accentColor)
                            .help("Fissata: il riordino automatico non la tocca")
                            .accessibilityLabel("Fissata")
                    }
                    if !item.isActive { TagLabel(text: "Disattivata", color: .secondary) }
                }
                Text(item.usage + (item.source == .learned ? " · salvata da un preventivo" : ""))
                    .font(.df(.footnote))
                    .monospacedDigit()
                    .foregroundStyle(item.isUnused ? Theme.extraInk : .secondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .trailing, spacing: 2) {
                Text(Format.currency(item.price))
                    .font(.df(.body).weight(.bold))
                    .monospacedDigit()
                    .contentTransition(.numericText(value: item.price))
                Text(item.unit == "a corpo" ? item.unit : "/ \(item.unit)")
                    .font(.df(.footnote)).foregroundStyle(.secondary)
            }
            .lineLimit(1)
            .fixedSize()
            actions
        }
        .opacity(item.isActive ? 1 : 0.6)
        .padding(.leading, 12)
        .padding(.trailing, 10)
        .frame(height: 54)
        .contentShape(.rect)
        .onHover { hovering = $0 }
        .accessibilityElement(children: .combine)
    }

    /// La tendina vera nasce solo sotto il puntatore: una per riga rallenterebbe lo scorrimento.
    @ViewBuilder
    private var actions: some View {
        if hovering {
            Menu { menu() } label: { Label("Azioni", systemImage: "ellipsis") }
                .menuStyle(.button)
                .menuIndicator(.hidden)
                .buttonStyle(RowIconButtonStyle())
                .fixedSize()
                .help("Azioni sulla voce")
        } else {
            Image(systemName: "ellipsis").font(.system(size: 13.5)).foregroundStyle(.tertiary)
                .frame(width: 26, height: 26)
                .accessibilityHidden(true)
        }
    }
}

/// Un pezzo del riquadro della categoria: ogni riga disegna il suo, così il
/// riquadro non va costruito tutto insieme.
private struct CardSlice: ViewModifier {
    let isFirst, isLast: Bool

    func body(content: Content) -> some View {
        let top = isFirst ? Theme.cardRadius : 0, bottom = isLast ? Theme.cardRadius : 0
        content
            .clipShape(.rect(topLeadingRadius: top, bottomLeadingRadius: bottom, bottomTrailingRadius: bottom, topTrailingRadius: top))
            .background(Theme.cardFill, in: .rect(topLeadingRadius: top, bottomLeadingRadius: bottom,
                                                  bottomTrailingRadius: bottom, topTrailingRadius: top))
            .overlay { Edge(isFirst: isFirst, isLast: isLast).stroke(Theme.hairline, lineWidth: 0.5) }
    }

    private struct Edge: Shape {
        let isFirst, isLast: Bool

        func path(in rect: CGRect) -> Path {
            let box = CGRect(x: rect.minX + 0.25, y: rect.minY + (isFirst ? 0.25 : 0), width: rect.width - 0.5,
                             height: rect.height - (isFirst ? 0.25 : 0) - (isLast ? 0.25 : 0))
            let radius = Theme.cardRadius
            return Path { path in
                if isFirst {
                    path.move(to: CGPoint(x: box.minX, y: box.minY + radius))
                    path.addArc(tangent1End: CGPoint(x: box.minX, y: box.minY), tangent2End: CGPoint(x: box.midX, y: box.minY), radius: radius)
                    path.addArc(tangent1End: CGPoint(x: box.maxX, y: box.minY), tangent2End: CGPoint(x: box.maxX, y: box.maxY), radius: radius)
                }
                if isLast {
                    path.move(to: CGPoint(x: box.maxX, y: box.maxY - radius))
                    path.addArc(tangent1End: CGPoint(x: box.maxX, y: box.maxY), tangent2End: CGPoint(x: box.midX, y: box.maxY), radius: radius)
                    path.addArc(tangent1End: CGPoint(x: box.minX, y: box.maxY), tangent2End: CGPoint(x: box.minX, y: box.minY), radius: radius)
                }
                for x in [box.minX, box.maxX] {
                    path.move(to: CGPoint(x: x, y: isFirst ? box.minY + radius : box.minY))
                    path.addLine(to: CGPoint(x: x, y: isLast ? box.maxY - radius : box.maxY))
                }
            }
        }
    }
}

/// La conferma prima di eliminare. Qui il cestino non c'è.
struct DeletePriceAlert: ViewModifier {
    @Environment(AppModel.self) private var model
    @Binding var request: String?
    let delete: (String) -> Void

    func body(content: Content) -> some View {
        let item = request.flatMap(model.store.price)
        content.alert("Eliminare «\(item?.description ?? "")»?",
                      isPresented: Binding { request != nil } set: { if !$0 { request = nil } }, presenting: item) { item in
            Button("Elimina", role: .destructive) { delete(item.id) }
            Button("Annulla", role: .cancel) {}
        } message: { item in
            Text("Non si può recuperare. I preventivi già fatti non cambiano."
                + (item.isActive ? " Se vuoi solo non vederla più, puoi disattivarla." : ""))
        }
    }
}
