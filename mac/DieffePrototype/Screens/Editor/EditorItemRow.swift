import SwiftUI

/// Una voce, come oggi: descrizione sopra a tutta larghezza e numeri sotto,
/// allineati alle intestazioni; su schermi molto larghi tutto su una riga.
struct EditorItemRow: View, Equatable {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let item: EditorItem
    let number: String
    let sectionID: String
    let countsInTotal: Bool
    let isReadOnly: Bool
    /// Il campo in cui si sta scrivendo, se è di questa voce.
    let focused: EditorField.ItemField?
    let model: QuoteEditorModel
    let ui: EditorUI
    let focus: EditorFocus
    let metrics: EditorMetrics
    /// La copia che segue il puntatore mentre si trascina.
    var isFloating = false

    @State private var hovering = false
    @State private var showAssistant = false
    @State private var showPhotos = false

    /// Si ridisegna solo se cambia qualcosa di suo, non se cambia il preventivo.
    nonisolated static func == (a: Self, b: Self) -> Bool {
        a.item == b.item && a.number == b.number && a.sectionID == b.sectionID && a.countsInTotal == b.countsInTotal
            && a.isReadOnly == b.isReadOnly && a.focused == b.focused && a.metrics == b.metrics
    }

    private var isFocused: Bool { focused != nil }
    private var showsTools: Bool { hovering || isFocused || showAssistant || showPhotos }

    var body: some View {
        ItemRowLayout(metrics: metrics, toolsWidth: toolsWidth) {
            numberLabel.itemSlot(.number)
            description.itemSlot(.text)
            tools.itemSlot(.tools)
            unit.itemSlot(.unit)
            numbers
            if showsFormatBar { FormatBar(formatter: ui.formatter).itemSlot(.formatBar).transition(.opacity) }
        }
        .padding(.horizontal, metrics.edge)
        .padding(.vertical, 8)
        .background {
            // Dove non c'è un campo, la voce si prende e si trascina.
            let empty = rowFill.contentShape(.rect)
            if isReadOnly { empty } else { empty.dragHandle(.item, item.id, model: model, ui: ui) }
        }
        .overlay(alignment: .top) { if !number.hasSuffix(".1"), !isFloating { Hairline() } }
        .contentShape(.rect)
        .calmHover($hovering)
        .contextMenu { menuItems }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Voce \(number)")
    }

    private var toolsWidth: CGFloat { item.toolsWidth(isReadOnly: isReadOnly, metrics) }

    private var rowFill: Color {
        if isFocused { return .accentColor.opacity(0.055) }
        return .primary.opacity(hovering && !isReadOnly ? 0.02 : 0)
    }

    private func animate(_ change: () -> Void) {
        withAnimation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion), change)
    }

    /// Invio: voce nuova subito sotto, col cursore nella descrizione.
    private func addBelow() {
        animate {
            let id = model.addItem(to: sectionID, after: item.id)
            ui.pendingFocus = .item(id, .description)
        }
    }

    // MARK: Pezzi

    private var numberLabel: some View {
        HStack(spacing: 4) {
            if !isReadOnly || isFloating {
                Image(systemName: "line.3.horizontal")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(hovering || isFloating ? .secondary : .quaternary)
                    .frame(width: 13)
                    .accessibilityHidden(true)
            }
            Text(number)
                .font(.system(size: 12.5, design: .monospaced))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .fixedSize()
        }
        .frame(width: metrics.number, height: metrics.rowHeight, alignment: .leading)
        // La maniglia è tutta la colonna del numero, per l'altezza della voce.
        .frame(maxHeight: .infinity, alignment: .top)
        .contentShape(.rect)
        .modifier(Grip(isOn: !isReadOnly, id: item.id, model: model, ui: ui))
    }

    private var showsFormatBar: Bool { !isReadOnly && focused == .description }

    /// Tab porta alla quantità; ⇧Tab alla voce prima, o alla nota della sezione.
    private func tab(_ forward: Bool) {
        guard !forward else { return focus.wrappedValue = .item(item.id, .quantity) }
        let items = model.section(sectionID)?.items ?? []
        if let index = items.firstIndex(where: { $0.id == item.id }), index > 0 {
            focus.wrappedValue = .item(items[index - 1].id, .discount)
        } else {
            focus.wrappedValue = .sectionNote(sectionID)
        }
    }

    private var description: some View {
        RichTextField(label: "Descrizione della voce \(number)", placeholder: "Descrizione del lavoro",
                      text: model.binding(item: item, \.description),
                      field: .item(item.id, .description), focus: focus, isReadOnly: isReadOnly,
                      formatter: ui.formatter, onSubmit: addBelow, onTab: tab, matches: ui.priceMatches) { view in
            ui.priceMatches.update(under: view, prices: model.priceList, pick: use) {
                ui.priceMatches.close()
                WritingPrefs.shared.showsPriceMatches = false
                ui.toast = "Listino nascosto mentre scrivi. Si riattiva dalle Impostazioni"
            }
        }
        .font(.df(.body))
    }

    /// Voce scelta «Dal listino»: testo, unità e prezzo; il cursore passa alla quantità.
    private func use(_ entry: PriceItem) {
        model.updateItem(item.id, "Voce dal listino") {
            $0.description = entry.description
            $0.unit = entry.unit
            $0.unitPrice = entry.price
        }
        focus.wrappedValue = .item(item.id, .quantity)
    }

    @ViewBuilder
    private var numbers: some View {
        Group {
            NumberField(label: "Quantità", value: model.binding(item: item, \.quantity),
                        field: .item(item.id, .quantity), focus: focus, isReadOnly: isReadOnly, onSubmit: addBelow)
                .itemSlot(.quantity)
            NumberField(label: "Prezzo", value: model.binding(item: item, \.unitPrice),
                        field: .item(item.id, .price), focus: focus, isReadOnly: isReadOnly, onSubmit: addBelow)
                .itemSlot(.price)
            NumberField(label: "Sconto percentuale", value: model.binding(item: item, \.discount),
                        field: .item(item.id, .discount), focus: focus, isReadOnly: isReadOnly, range: 0...100, onSubmit: addBelow)
                .itemSlot(.discount)
        }
        .font(.df(.callout))
        Money(item.total)
            .font(.df(.body).weight(.semibold))
            .foregroundStyle(countsInTotal ? .primary : .secondary)
            .minimumScaleFactor(0.8)
            .padding(.trailing, EditorMetrics.inset)
            .frame(maxWidth: .infinity, minHeight: metrics.rowHeight, alignment: .trailing)
            .accessibilityLabel("Totale della voce \(Format.currency(item.total))")
            .itemSlot(.total)
    }

    @ViewBuilder
    private var unit: some View {
        if isReadOnly {
            Text(item.unit)
                .frame(maxWidth: .infinity, alignment: .leading)
                .modifier(FieldBox(isFocused: false, isReadOnly: true))
        } else {
            Menu {
                Picker("Unità di misura", selection: Binding(get: { item.unit }, set: { unit in
                    model.updateItem(item.id, "Unità di misura") { $0.unit = unit }
                })) {
                    ForEach(QuoteOptions.units, id: \.self) { Text($0).tag($0) }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            } label: {
                HStack(spacing: 4) {
                    Text(item.unit).lineLimit(1)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
                .modifier(FieldBox(isFocused: false, isReadOnly: false, quiet: false))
            }
            .menuStyle(.button)
            .buttonStyle(.plain)
            .menuIndicator(.hidden)
            .accessibilityLabel("Unità di misura: \(item.unit)")
        }
    }

    // MARK: Azioni

    /// Compaiono al passaggio del puntatore o mentre si scrive: le voci ferme
    /// non portano con sé cinque pulsanti invisibili. Il posto resta sempre loro.
    private var tools: some View {
        HStack(spacing: 2) {
            if !isReadOnly, InspectorTab.available.contains(.assistant) {
                tool {
                    Button { showAssistant = true } label: { Label("Migliora con l'assistente", systemImage: "sparkles") }
                        .buttonStyle(RowIconButtonStyle(tint: .purple))
                        .disabled(item.description.count < 3)
                        .help(item.description.count < 3 ? "Scrivi prima una descrizione" : "Migliora testo e prezzo con l'assistente")
                        .roundPopover(isPresented: $showAssistant) {
                            ItemAssistant(item: item, model: model) { showAssistant = false }
                        }
                }
            }
            if !isReadOnly || item.photos > 0 {
                tool(always: item.photos > 0) { photos }
            }
            if !isReadOnly {
                tool(always: isInPriceList) {
                    Button { togglePriceList() } label: {
                        Label(priceListTitle, systemImage: isInPriceList ? "bookmark.fill" : "bookmark")
                            .contentTransition(.symbolEffect(.replace))
                    }
                    .buttonStyle(RowIconButtonStyle(tint: isInPriceList ? .accentColor : .secondary))
                    .disabled(item.description.isEmpty)
                    .help(isInPriceList ? "È nel listino: clicca per toglierla" : "Salva nel listino")
                }
                tool {
                    Button { duplicate() } label: { Label("Duplica voce", systemImage: "plus.square.on.square") }
                        .buttonStyle(RowIconButtonStyle())
                        .help("Duplica (⌘D)")
                }
                tool {
                    Button { delete() } label: { Label("Elimina voce", systemImage: "trash") }
                        .buttonStyle(RowIconButtonStyle())
                        .help("Elimina dal preventivo (⌥⌘⌫)")
                }
            }
        }
        .frame(height: metrics.rowHeight)
        .animation(Motion.resolve(Motion.snappy, reduceMotion: reduceMotion), value: showsTools)
    }

    @ViewBuilder
    private func tool(always: Bool = false, @ViewBuilder _ content: () -> some View) -> some View {
        if showsTools || always { content().transition(.opacity) } else { Color.clear.frame(width: 26, height: 26) }
    }

    private var photos: some View {
        Button { showPhotos = true } label: { Label("Foto della voce", systemImage: "photo") }
            .buttonStyle(RowIconButtonStyle())
            .overlay(alignment: .topTrailing) {
                if item.photos > 0 {
                    Text("\(item.photos)")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(minWidth: 14, minHeight: 14)
                        .background(Color.accentColor, in: .capsule)
                        .offset(x: 1, y: -1)
                        .allowsHitTesting(false)
                }
            }
            .help(item.photos > 0 ? Format.count(item.photos, "foto", "foto") : "Aggiungi foto")
            .roundPopover(isPresented: $showPhotos) {
                PhotoGrid(count: item.photos, columns: 3, isReadOnly: isReadOnly) {
                    model.updateItem(item.id, "Aggiungi foto") { $0.photos += 1 }
                } remove: {
                    model.updateItem(item.id, "Elimina foto") { $0.photos -= 1 }
                }
                .padding(14)
                .frame(width: 290)
            }
    }

    @ViewBuilder
    private var menuItems: some View {
        if !isReadOnly {
            Button("Nuova voce sotto", systemImage: "plus") { addBelow() }
            Button("Duplica", systemImage: "plus.square.on.square") { duplicate() }
            Button(priceListTitle, systemImage: isInPriceList ? "bookmark.slash" : "bookmark") { togglePriceList() }
                .disabled(item.description.isEmpty)
            Divider()
            Button("Sposta su", systemImage: "arrow.up") { animate { model.nudgeItem(item.id, by: -1) } }
            Button("Sposta giù", systemImage: "arrow.down") { animate { model.nudgeItem(item.id, by: 1) } }
            Divider()
            Button("Elimina", systemImage: "trash", role: .destructive) { delete() }
        } else {
            Button("Copia descrizione", systemImage: "doc.on.doc") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(RichText.plain(item.description), forType: .string)
            }
        }
    }

    private var isInPriceList: Bool { model.isInPriceList(item.id) }
    private var priceListTitle: String { isInPriceList ? "Togli dal listino" : "Salva nel listino" }

    /// Il segnalibro si accende e si spegne: la voce del preventivo non cambia.
    private func togglePriceList() {
        animate {
            let saved = model.togglePriceList(item)
            ui.toast = saved ? "Voce \(number) salvata nel listino" : "Voce \(number) tolta dal listino"
        }
    }

    private func duplicate() {
        animate { if let id = model.duplicateItem(item.id) { ui.pendingFocus = .item(id, .description) } }
    }

    private func delete() {
        if isFocused { focus.wrappedValue = nil }
        animate { model.deleteItem(item.id) }
    }
}

// MARK: - Disposizione

/// Maniglia della voce: mano aperta e trascinamento.
private struct Grip: ViewModifier {
    let isOn: Bool
    let id: String
    let model: QuoteEditorModel
    let ui: EditorUI

    func body(content: Content) -> some View {
        if isOn {
            content.pointerStyle(.grabIdle).dragHandle(.item, id, model: model, ui: ui).help("Trascina per spostare")
        } else {
            content
        }
    }
}

private enum ItemSlot: LayoutValueKey, CaseIterable {
    case number, text, tools, unit, quantity, price, discount, total, formatBar
    static let defaultValue: ItemSlot? = nil
}

private extension View {
    func itemSlot(_ slot: ItemSlot) -> some View { layoutValue(key: ItemSlot.self, value: slot) }
}

/// Una voce lontana dallo schermo tiene solo il suo posto, alto giusto: i campi
/// nascono poco prima che arrivi, una voce per volta, così lo scorrimento non
/// inciampa. Un preventivo da 70 voci pesa come uno da 15.
struct NearbyRow<Row: View>: View {
    let item: EditorItem
    let isFocused: Bool
    let isReadOnly: Bool
    let model: QuoteEditorModel
    let ui: EditorUI
    let metrics: EditorMetrics
    @ViewBuilder let row: Row
    @State private var isBuilt = false
    /// Sua e basta: la stessa voce può esistere due volte mentre una pagina sostituisce l'altra.
    @State private var key = UUID()

    private enum Distance { case visible, near, far }

    var body: some View {
        Group {
            if isBuilt || isFocused || ui.awaitedItem == item.id {
                row
            } else {
                ItemRowLayout(metrics: metrics, toolsWidth: item.toolsWidth(isReadOnly: isReadOnly, metrics)) {
                    TextPlace(source: item.description) { Color.clear }.itemSlot(.text)
                }
                .padding(.horizontal, metrics.edge)
                .padding(.vertical, 8)
            }
        }
        .onGeometryChange(for: Distance.self) { [isBuilt, isLong = model.isLong] geometry in
            guard let screen = geometry.bounds(of: .scrollView(axis: .vertical)) else { return .visible }
            let frame = CGRect(origin: .zero, size: geometry.size)
            if screen.intersects(frame) { return .visible }
            // Si smonta più lontano di dove si costruisce: niente avanti e indietro sul bordo.
            return !isLong || screen.insetBy(dx: 0, dy: isBuilt ? -1600 : -900).intersects(frame) ? .near : .far
        } action: { distance in
            switch distance {
            case .visible:
                RowQueue.shared.remove(key)
                isBuilt = true
            case .near: if !isBuilt { RowQueue.shared.add(key) { isBuilt = true } }
            case .far:
                RowQueue.shared.remove(key)
                isBuilt = false
            }
        }
        .onDisappear { RowQueue.shared.remove(key) }
    }
}

/// Costruisce le voci vicine una per volta, tra un fotogramma e l'altro.
@MainActor
private final class RowQueue {
    static let shared = RowQueue()
    private var waiting: [(id: UUID, build: () -> Void)] = []
    private var worker: Task<Void, Never>?

    func add(_ id: UUID, _ build: @escaping () -> Void) {
        remove(id)
        waiting.append((id, build))
        guard worker == nil else { return }
        worker = Task {
            while !waiting.isEmpty {
                try? await Task.sleep(for: .milliseconds(24))
                if !waiting.isEmpty { waiting.removeFirst().build() }
            }
            worker = nil
        }
    }

    func remove(_ id: UUID) { waiting.removeAll { $0.id == id } }
}

private struct TextPlace: Layout {
    let source: String

    func makeCache(subviews: Subviews) -> [CGFloat: CGFloat] { [:] }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout [CGFloat: CGFloat]) -> CGSize {
        let width = proposal.width ?? 400
        if let height = cache[width] { return CGSize(width: width, height: height) }
        let height = RichTextView.height(of: source, width: width - EditorMetrics.inset * 2) + 10
        cache = [width: height]
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout [CGFloat: CGFloat]) {}
}

private extension EditorItem {
    func toolsWidth(isReadOnly: Bool, _ metrics: EditorMetrics) -> CGFloat { !isReadOnly ? metrics.actions : photos > 0 ? 26 : 0 }
}

/// Le colonne hanno larghezze fisse: si misura solo l'altezza della descrizione.
/// Con le pile normali ogni riga veniva misurata decine di volte a ogni fotogramma.
private struct ItemRowLayout: Layout {
    let metrics: EditorMetrics
    let toolsWidth: CGFloat

    private func textWidth(_ width: CGFloat) -> CGFloat {
        let tools = toolsWidth > 0 || metrics.oneLine ? (metrics.oneLine ? metrics.actions : toolsWidth) + metrics.gap : 0
        let numbers = metrics.oneLine ? metrics.numbersWidth + metrics.gap * 5 : 0
        return max(width - metrics.number - metrics.gap - tools - numbers, 40)
    }

    private func find(_ slot: ItemSlot, _ subviews: Subviews) -> LayoutSubview? { subviews.first { $0[ItemSlot.self] == slot } }

    private func textHeight(_ width: CGFloat, _ subviews: Subviews) -> CGFloat {
        max(find(.text, subviews)?.sizeThatFits(.init(width: textWidth(width), height: nil)).height ?? 0, metrics.rowHeight)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 800
        let bar = find(.formatBar, subviews) != nil
        var height = textHeight(width, subviews)
        if metrics.oneLine {
            if bar { height += 4 + metrics.rowHeight }
        } else {
            height += 4 + metrics.rowHeight
            if bar, !metrics.formatBarFits { height += 4 + metrics.rowHeight }
        }
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let row = metrics.rowHeight, gap = metrics.gap
        let textX = bounds.minX + metrics.number + gap
        let textW = textWidth(bounds.width), textH = textHeight(bounds.width, subviews)
        let bar = find(.formatBar, subviews)
        var numbersY = bounds.minY
        if !metrics.oneLine { numbersY += textH + 4 + (bar != nil && !metrics.formatBarFits ? row + 4 : 0) }

        func place(_ view: LayoutSubview?, _ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat) {
            view?.place(at: CGPoint(x: x, y: y), proposal: .init(width: width, height: height))
        }
        place(find(.number, subviews), bounds.minX, bounds.minY, metrics.number, bounds.height)
        place(find(.text, subviews), textX, bounds.minY, textW, textH)
        let toolsX = metrics.oneLine ? bounds.maxX - metrics.actions + (metrics.actions - toolsWidth) : bounds.maxX - toolsWidth
        place(find(.tools, subviews), toolsX, bounds.minY, toolsWidth, row)
        var x = metrics.oneLine ? textX + textW + gap : bounds.maxX - metrics.numbersWidth - gap * 4
        for (slot, width) in [(ItemSlot.unit, metrics.unit), (.quantity, metrics.quantity), (.price, metrics.price),
                              (.discount, metrics.discount), (.total, metrics.total)] {
            place(find(slot, subviews), x, numbersY, width, row)
            x += width + gap
        }
        let barY = metrics.oneLine || !metrics.formatBarFits ? bounds.minY + textH + 4 : numbersY
        bar?.place(at: CGPoint(x: textX, y: barY), proposal: .unspecified)
    }

    // Nessuna guida di allineamento da cercare dentro le righe.
    func explicitAlignment(of guide: HorizontalAlignment, in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGFloat? { nil }
    func explicitAlignment(of guide: VerticalAlignment, in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGFloat? { nil }
}

// MARK: - Assistente della voce

/// Testo migliorato e prezzo consigliato, accanto alla voce (finto nel
/// prototipo: sul server `ai/improve-description` e `ai/suggest-price`).
private struct ItemAssistant: View {
    let item: EditorItem
    let model: QuoteEditorModel
    let close: () -> Void
    @State private var ready = false

    private var improved: String {
        let text = RichText.plain(item.description).trimmingCharacters(in: .whitespacesAndNewlines)
        let sentence = text.prefix(1).uppercased() + text.dropFirst()
        let suffix = "materiali di consumo, pulizia e smaltimento compresi"
        return sentence.contains(suffix) ? sentence : "\(sentence), \(suffix)"
    }
    /// La voce del listino con più parole in comune.
    private var match: PriceItem? {
        let words = Set(RichText.plain(item.description).lowercased().split(whereSeparator: { !$0.isLetter }).filter { $0.count > 3 })
        let scored = model.priceList.map { entry in
            (entry, words.intersection(entry.description.lowercased().split(whereSeparator: { !$0.isLetter })).count)
        }
        return scored.max { $0.1 < $1.1 }.flatMap { $0.1 > 0 ? $0.0 : nil }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                AssistantOrb(size: 18)
                Text(ready ? "Proposta dell'assistente" : "Sto leggendo la voce…").font(.df(.headline))
            }
            if ready {
                VStack(alignment: .leading, spacing: 6) {
                    Text(improved).font(.df(.callout)).fixedSize(horizontal: false, vertical: true)
                    Button("Usa il testo") {
                        model.updateItem(item.id, "Testo dell'assistente") { $0.description = improved }
                        close()
                    }
                    .buttonStyle(.glass)
                }
                if let match {
                    Divider()
                    VStack(alignment: .leading, spacing: 6) {
                        Text("\(Format.currency(match.price)) / \(match.unit)").font(.df(.headline)).monospacedDigit()
                        Text("Dal tuo listino: «\(match.description)».")
                            .font(.df(.footnote)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        Button("Usa il prezzo") {
                            model.updateItem(item.id, "Prezzo dell'assistente") { $0.unitPrice = match.price; $0.unit = match.unit }
                            close()
                        }
                        .buttonStyle(.glass)
                    }
                }
            } else {
                ProgressView().controlSize(.small).frame(maxWidth: .infinity, minHeight: 60)
            }
        }
        .padding(16)
        .frame(width: 330, alignment: .leading)
        .task {
            try? await Task.sleep(for: .milliseconds(900))
            withAnimation(Motion.smooth) { ready = true }
        }
    }
}

// MARK: - Foto

/// Griglia di foto finte, usata dalle voci e dal sopralluogo.
struct PhotoGrid: View {
    let count: Int
    let columns: Int
    let isReadOnly: Bool
    let add: () -> Void
    let remove: () -> Void

    private static let tones: [UInt32] = [0x8FA3B8, 0xB59E86, 0x93A88F, 0xA596B3, 0xB0A07A, 0x7F9FA8]

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: columns), spacing: 8) {
            ForEach(0..<count, id: \.self) { index in
                PhotoPlaceholder(tone: Color(hex: Self.tones[index % Self.tones.count]), isReadOnly: isReadOnly, remove: remove)
            }
            if !isReadOnly {
                Button(action: add) {
                    RoundedRectangle(cornerRadius: Theme.photoRadius)
                        .strokeBorder(.secondary.opacity(0.4), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                        .overlay { Image(systemName: "plus").font(.system(size: 16)).foregroundStyle(.secondary) }
                        .aspectRatio(1, contentMode: .fit)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Aggiungi foto")
            }
        }
        .animation(Motion.smooth, value: count)
    }
}

private struct PhotoPlaceholder: View {
    let tone: Color
    let isReadOnly: Bool
    let remove: () -> Void
    @State private var hovering = false

    var body: some View {
        RoundedRectangle(cornerRadius: Theme.photoRadius)
            .fill(tone.gradient)
            .overlay { Image(systemName: "photo").font(.system(size: 18)).foregroundStyle(.white.opacity(0.85)) }
            .aspectRatio(1, contentMode: .fit)
            .overlay(alignment: .topTrailing) {
                if hovering, !isReadOnly {
                    Button("Elimina foto", systemImage: "xmark.circle.fill", action: remove)
                        .labelStyle(.iconOnly)
                        .buttonStyle(.plain)
                        .font(.system(size: 16))
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(.white, .black.opacity(0.55))
                        .padding(5)
                }
            }
            .onHover { hovering = $0 }
            .accessibilityLabel("Foto")
    }
}
