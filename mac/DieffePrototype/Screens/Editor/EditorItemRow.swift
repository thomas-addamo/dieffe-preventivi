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
    /// Accanto alla voce in cui si scrive: Tab ci deve poter entrare.
    var isNear = false
    /// La copia che segue il puntatore mentre si trascina.
    var isFloating = false

    @State private var hovering = false
    @State private var showAssistant = false
    @State private var showPhotos = false

    /// Si ridisegna solo se cambia qualcosa di suo, non se cambia il preventivo.
    nonisolated static func == (a: Self, b: Self) -> Bool {
        a.item == b.item && a.number == b.number && a.sectionID == b.sectionID && a.countsInTotal == b.countsInTotal
            && a.isReadOnly == b.isReadOnly && a.focused == b.focused && a.isNear == b.isNear && a.metrics == b.metrics
    }

    private var isFocused: Bool { focused != nil }
    private var showsTools: Bool { hovering || isFocused || showAssistant || showPhotos }

    /// Una voce ferma è un disegno solo, uguale identico: i campi veri nascono quando ci
    /// passa sopra il puntatore o ci si scrive. Un preventivo da 70 voci scorre come uno da 5.
    private var isLive: Bool {
        isFloating || showsTools || isNear || ui.awaitedItem == item.id || NSWorkspace.shared.isVoiceOverEnabled
    }

    var body: some View {
        ZStack {
            if isLive { live } else {
                StillRow(item: item, number: number, countsInTotal: countsInTotal, isReadOnly: isReadOnly, metrics: metrics) { field in
                    // Il campo ancora non c'è: prima nasce, poi riceve il cursore.
                    ui.pendingFocus = .item(item.id, field)
                }
            }
        }
        .calmHover($hovering)
    }

    private var live: some View {
        ItemRowLayout(metrics: metrics, toolsWidth: toolsWidth) {
            numberLabel.itemSlot(.number)
            description.itemSlot(.text)
            tools.itemSlot(.tools)
            unit.itemSlot(.unit)
            numbers
            if showsFormatBar { FormatBar(formatter: ui.formatter).itemSlot(.formatBar).transition(.opacity) }
        }
        .padding(.horizontal, metrics.edge)
        .padding(.vertical, ItemRowLayout.vertical)
        .background {
            // Dove non c'è un campo, la voce si prende e si trascina.
            let empty = rowFill.contentShape(.rect)
            if isReadOnly { empty } else { empty.dragHandle(.item, item.id, model: model, ui: ui) }
        }
        .overlay(alignment: .top) { if !number.hasSuffix(".1"), !isFloating { Hairline() } }
        .contentShape(.rect)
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

    fileprivate static let placeholder = "Descrizione del lavoro"

    private var description: some View {
        RichTextField(label: "Descrizione della voce \(number)", placeholder: Self.placeholder,
                      text: model.binding(item: item, \.description),
                      field: .item(item.id, .description), focus: focus, isReadOnly: isReadOnly,
                      formatter: ui.formatter, onSubmit: addBelow, onTab: tab, matches: ui.pastMatches) { view in
            ui.pastMatches.update(under: view, items: model.pastItems, pick: use) {
                ui.pastMatches.close()
                WritingPrefs.shared.showsPriceMatches = false
                ui.toast = "Suggerimenti nascosti. Si riattivano dalle Impostazioni"
            }
        }
        .font(.df(.body))
    }

    /// Voce scelta dai preventivi passati: testo, unità e prezzo; il cursore passa alla quantità.
    private func use(_ entry: PastItem) {
        model.updateItem(item.id, "Voce dai preventivi passati") {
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
                    ForEach(QuoteOptions.units(with: item.unit), id: \.self) { Text($0).tag($0) }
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
            if !isReadOnly || item.images.count > 0 {
                tool(always: item.images.count > 0) { photos }
            }
            if !isReadOnly {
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
                if item.images.count > 0 {
                    Text("\(item.images.count)")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(minWidth: 14, minHeight: 14)
                        .background(Color.accentColor, in: .capsule)
                        .offset(x: 1, y: -1)
                        .allowsHitTesting(false)
                }
            }
            .help(item.images.count > 0 ? Format.count(item.images.count, "foto", "foto") : "Aggiungi foto")
            .roundPopover(isPresented: $showPhotos) {
                PhotoGrid(images: item.images, columns: 3, isReadOnly: isReadOnly) { files in
                    await model.addPhotos(files, to: item.id)
                } remove: { photo in
                    withAnimation(Motion.smooth) { model.deletePhoto(photo.id, from: item.id) }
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

/// Aprendo un preventivo le voci sullo schermo ci sono subito; le altre tengono il
/// posto, alto giusto, e arrivano nei decimi di secondo dopo, poche per volta.
struct NearbyRow<Row: View>: View {
    let item: EditorItem
    let isFocused: Bool
    let isReadOnly: Bool
    let ui: EditorUI
    let metrics: EditorMetrics
    @ViewBuilder let row: Row
    @State private var isBuilt = false
    /// Sua e basta: la stessa voce può esistere due volte mentre una pagina sostituisce l'altra.
    @State private var key = UUID()

    var body: some View {
        if isBuilt || isFocused || ui.awaitedItem == item.id {
            row.onAppear { isBuilt = true }
        } else {
            StillRowPlace(metrics: metrics, toolsWidth: item.toolsWidth(isReadOnly: isReadOnly, metrics), source: item.description) { Color.clear }
            .onGeometryChange(for: Bool.self) { geometry in
                guard let screen = geometry.bounds(of: .scrollView(axis: .vertical)) else { return true }
                return screen.intersects(CGRect(origin: .zero, size: geometry.size))
            } action: { isVisible in
                if isVisible { isBuilt = true } else { RowQueue.shared.add(key) { isBuilt = true } }
            }
            .onDisappear { RowQueue.shared.remove(key) }
        }
    }
}

/// Costruisce le voci fuori dallo schermo poche per volta, tra un fotogramma e l'altro.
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
                try? await Task.sleep(for: .milliseconds(16))
                for _ in 0..<min(2, waiting.count) { waiting.removeFirst().build() }
            }
            worker = nil
        }
    }

    func remove(_ id: UUID) { waiting.removeAll { $0.id == id } }
}

// MARK: - Voce ferma

private struct Awakes: ViewModifier {
    let isOn: Bool
    let action: (CGPoint) -> Void

    func body(content: Content) -> some View {
        if isOn { content.onTapGesture { action($0) } } else { content }
    }
}

/// La voce quando non ci si lavora: un solo disegno con gli stessi caratteri, le stesse
/// misure e lo stesso motore di testo dei campi, così svegliandosi non si sposta niente.
private struct StillRow: View {
    @Environment(\.colorScheme) private var scheme
    let item: EditorItem
    let number: String
    let countsInTotal: Bool
    let isReadOnly: Bool
    let metrics: EditorMetrics
    /// Un clic arrivato prima che la voce si svegli mette comunque il cursore al suo posto.
    let wake: (EditorField.ItemField) -> Void
    @State private var drawn = Drawn()

    /// Quanto era grande l'ultimo disegno: serve a capire su che casella si è cliccato.
    private final class Drawn { var size = CGSize.zero }

    private var layout: ItemRowLayout { ItemRowLayout(metrics: metrics, toolsWidth: item.toolsWidth(isReadOnly: isReadOnly, metrics)) }

    private func field(at point: CGPoint) -> EditorField.ItemField {
        let slots = slots(drawn.size)
        let numbers: [(ItemSlot, EditorField.ItemField)] = [(.quantity, .quantity), (.price, .price), (.discount, .discount)]
        return numbers.first { slots[$0.0]?.insetBy(dx: -4, dy: -6).contains(point) == true }?.1 ?? .description
    }

    private func slots(_ size: CGSize) -> [ItemSlot: CGRect] {
        layout.slots(in: CGRect(origin: .zero, size: size).insetBy(dx: metrics.edge, dy: ItemRowLayout.vertical), hasBar: false)
    }

    var body: some View {
        StillRowPlace(metrics: metrics, toolsWidth: layout.toolsWidth, source: item.description) {
            Canvas {
                drawn.size = $1
                draw(&$0, slots($1), $1)
            }
        }
        .contentShape(.rect)
        .modifier(Awakes(isOn: !isReadOnly) { wake(field(at: $0)) })
        .accessibilityElement()
        .accessibilityLabel("Voce \(number), \(RichText.plain(item.description)), \(ItalianNumber.string(item.quantity)) \(item.unit), \(Format.currency(item.total))")
    }

    private func draw(_ context: inout GraphicsContext, _ slots: [ItemSlot: CGRect], _ size: CGSize) {
        let inset = EditorMetrics.inset
        if !number.hasSuffix(".1") { context.fill(Path(CGRect(x: 0, y: 0, width: size.width, height: 0.5)), with: .color(Theme.hairline)) }

        if let slot = slots[.number] {
            var x = slot.minX
            let middle = slot.minY + metrics.rowHeight / 2
            if !isReadOnly {
                let grip = Text(Image(systemName: "line.3.horizontal")).font(.system(size: 11, weight: .semibold)).foregroundStyle(.quaternary)
                context.draw(grip, at: CGPoint(x: x + 6.5, y: middle))
                x += 17
            }
            context.draw(Text(number).font(.system(size: 12.5, design: .monospaced)).foregroundStyle(.secondary),
                         at: CGPoint(x: x, y: middle), anchor: .leading)
        }
        if let slot = slots[.text]?.insetBy(dx: inset, dy: 5) {
            if item.description.isEmpty {
                if !isReadOnly {
                    context.draw(Text(EditorItemRow.placeholder).font(.df(.body)).foregroundStyle(.tertiary), at: slot.origin, anchor: .topLeading)
                }
            } else {
                var copy = context
                copy.translateBy(x: slot.minX, y: slot.minY)
                copy.withCGContext { RichTextView.draw(item.description, width: slot.width, dark: scheme == .dark, in: $0) }
            }
        }
        if let slot = slots[.unit] {
            let text = context.resolve(Text(item.unit).font(.df(isReadOnly ? .body : .callout)))
            box(&context, slot, text)
            context.draw(text, at: CGPoint(x: slot.minX + inset, y: slot.minY + 5), anchor: .topLeading)
            if !isReadOnly {
                let arrows = Text(Image(systemName: "chevron.up.chevron.down")).font(.system(size: 9, weight: .semibold)).foregroundStyle(.secondary)
                context.draw(arrows, at: CGPoint(x: slot.maxX - inset, y: slot.minY + 5 + text.measure(in: size).height / 2), anchor: .trailing)
            }
        }
        for (kind, value) in [(ItemSlot.quantity, item.quantity), (.price, item.unitPrice), (.discount, item.discount)] {
            guard let slot = slots[kind] else { continue }
            let text = context.resolve(Text(ItalianNumber.string(value)).font(.df(.callout)).monospacedDigit())
            box(&context, slot, text)
            context.draw(text, at: CGPoint(x: slot.maxX - inset, y: slot.minY + 5), anchor: .topTrailing)
        }
        if let slot = slots[.total] {
            let text = context.resolve(Text(Format.currency(item.total)).font(.df(.body).weight(.semibold)).monospacedDigit()
                .foregroundStyle(countsInTotal ? .primary : .secondary))
            let scale = min(1, max(0.8, (slot.width - inset) / max(text.measure(in: size).width, 1)))
            var copy = context
            copy.translateBy(x: slot.maxX - inset, y: slot.minY + metrics.rowHeight / 2)
            copy.scaleBy(x: scale, y: scale)
            copy.draw(text, at: .zero, anchor: .trailing)
        }
        if item.photos > 0, let slot = slots[.tools] { photos(&context, slot) }
    }

    /// Il fondo grigio di un numero.
    private func box(_ context: inout GraphicsContext, _ slot: CGRect, _ text: GraphicsContext.ResolvedText) {
        guard !isReadOnly else { return }
        let height = text.measure(in: slot.size).height + 10
        context.fill(Path(roundedRect: CGRect(x: slot.minX, y: slot.minY, width: slot.width, height: height), cornerRadius: 7),
                     with: .style(.primary.opacity(0.045)))
    }

    private func photos(_ context: inout GraphicsContext, _ slot: CGRect) {
        let before: CGFloat = !isReadOnly && InspectorTab.available.contains(.assistant) ? 28 : 0
        let button = CGRect(x: slot.minX + before, y: slot.minY + (metrics.rowHeight - 26) / 2, width: 26, height: 26)
        context.draw(Text(Image(systemName: "photo")).font(.system(size: 13.5)).foregroundStyle(.secondary), at: CGPoint(x: button.midX, y: button.midY))
        let count = context.resolve(Text("\(item.photos)").font(.system(size: 9.5, weight: .bold)).foregroundStyle(.white))
        let width = max(14, count.measure(in: slot.size).width)
        let badge = CGRect(x: button.maxX + 1 - width, y: button.minY - 1, width: width, height: 14)
        context.fill(Path(roundedRect: badge, cornerRadius: 7), with: .color(.accentColor))
        context.draw(count, at: CGPoint(x: badge.midX, y: badge.midY))
    }
}

/// L'altezza di una voce, senza costruirla.
private struct StillRowPlace: Layout {
    let metrics: EditorMetrics
    let toolsWidth: CGFloat
    let source: String

    func makeCache(subviews: Subviews) -> [CGFloat: CGFloat] { [:] }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout [CGFloat: CGFloat]) -> CGSize {
        let width = proposal.width ?? 800
        if let height = cache[width] { return CGSize(width: width, height: height) }
        let row = ItemRowLayout(metrics: metrics, toolsWidth: toolsWidth)
        let text = RichTextView.height(of: source, width: row.textWidth(width - metrics.edge * 2) - EditorMetrics.inset * 2) + 10
        let height = row.height(text: max(text, metrics.rowHeight), hasBar: false) + ItemRowLayout.vertical * 2
        cache = [width: height]
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout [CGFloat: CGFloat]) {
        for view in subviews { view.place(at: bounds.origin, proposal: .init(bounds.size)) }
    }

    func explicitAlignment(of guide: HorizontalAlignment, in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout [CGFloat: CGFloat]) -> CGFloat? { nil }
    func explicitAlignment(of guide: VerticalAlignment, in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout [CGFloat: CGFloat]) -> CGFloat? { nil }
}

private extension EditorItem {
    func toolsWidth(isReadOnly: Bool, _ metrics: EditorMetrics) -> CGFloat { !isReadOnly ? metrics.actions : photos > 0 ? 26 : 0 }
}

/// Le colonne hanno larghezze fisse: si misura solo l'altezza della descrizione.
/// Con le pile normali ogni riga veniva misurata decine di volte a ogni fotogramma.
private struct ItemRowLayout: Layout {
    let metrics: EditorMetrics
    let toolsWidth: CGFloat

    static let vertical: CGFloat = 8

    func textWidth(_ width: CGFloat) -> CGFloat {
        let tools = toolsWidth > 0 || metrics.oneLine ? (metrics.oneLine ? metrics.actions : toolsWidth) + metrics.gap : 0
        let numbers = metrics.oneLine ? metrics.numbersWidth + metrics.gap * 5 : 0
        return max(width - metrics.number - metrics.gap - tools - numbers, 40)
    }

    func height(text: CGFloat, hasBar: Bool) -> CGFloat {
        let line = 4 + metrics.rowHeight
        if metrics.oneLine { return text + (hasBar ? line : 0) }
        return text + line + (hasBar && !metrics.formatBarFits ? line : 0)
    }

    /// Dove sta ogni pezzo: lo usano i campi veri e il disegno della voce ferma.
    func slots(in bounds: CGRect, hasBar: Bool) -> [ItemSlot: CGRect] {
        let row = metrics.rowHeight, gap = metrics.gap
        let text = CGRect(x: bounds.minX + metrics.number + gap, y: bounds.minY, width: textWidth(bounds.width),
                          height: bounds.height - height(text: 0, hasBar: hasBar))
        let numbersY = metrics.oneLine ? bounds.minY : bounds.maxY - row
        var slots: [ItemSlot: CGRect] = [
            .number: CGRect(x: bounds.minX, y: bounds.minY, width: metrics.number, height: bounds.height),
            .text: text,
            .tools: CGRect(x: bounds.maxX - toolsWidth, y: bounds.minY, width: toolsWidth, height: row),
            .formatBar: CGRect(x: text.minX, y: metrics.oneLine || !metrics.formatBarFits ? text.maxY + 4 : numbersY, width: 0, height: row),
        ]
        var x = metrics.oneLine ? text.maxX + gap : bounds.maxX - metrics.numbersWidth - gap * 4
        for (slot, width) in [(ItemSlot.unit, metrics.unit), (.quantity, metrics.quantity), (.price, metrics.price),
                              (.discount, metrics.discount), (.total, metrics.total)] {
            slots[slot] = CGRect(x: x, y: numbersY, width: width, height: row)
            x += width + gap
        }
        return slots
    }

    private func find(_ slot: ItemSlot, _ subviews: Subviews) -> LayoutSubview? { subviews.first { $0[ItemSlot.self] == slot } }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 800
        let text = find(.text, subviews)?.sizeThatFits(.init(width: textWidth(width), height: nil)).height ?? 0
        return CGSize(width: width, height: height(text: max(text, metrics.rowHeight), hasBar: find(.formatBar, subviews) != nil))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let slots = slots(in: bounds, hasBar: find(.formatBar, subviews) != nil)
        for view in subviews {
            guard let slot = view[ItemSlot.self], let frame = slots[slot] else { continue }
            view.place(at: frame.origin, proposal: slot == .formatBar ? .unspecified : .init(frame.size))
        }
    }

    // Nessuna guida di allineamento da cercare dentro le righe.
    func explicitAlignment(of guide: HorizontalAlignment, in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGFloat? { nil }
    func explicitAlignment(of guide: VerticalAlignment, in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGFloat? { nil }
}

// MARK: - Assistente della voce

/// «Migliora»: testo e prezzo si chiedono insieme e arrivano ognuno per conto suo.
private struct ItemAssistant: View {
    private enum Answer<Value> { case waiting, ready(Value), failed(String) }

    let item: EditorItem
    let model: QuoteEditorModel
    let close: () -> Void
    @State private var text = Answer<String>.waiting
    @State private var price = Answer<Assistant.Suggestion>.waiting

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                AssistantOrb(size: 18)
                Text("Proposta dell'assistente").font(.df(.headline))
            }
            part("Testo", text, waiting: "Rileggo la voce…") { new in
                if new == item.description {
                    Label("Il testo è già corretto.", systemImage: "checkmark.circle").foregroundStyle(.secondary)
                } else {
                    ScrollView { Text(RichText.plain(new)).frame(maxWidth: .infinity, alignment: .leading) }
                        .frame(maxHeight: 220)
                        .fixedSize(horizontal: false, vertical: true)
                    Button("Usa il testo") {
                        model.updateItem(item.id, "Testo dell'assistente") { $0.description = new }
                        close()
                    }
                    .buttonStyle(.glass)
                }
            }
            Divider()
            part("Prezzo", price, waiting: "Cerco il prezzo…") { new in
                Text("\(Format.currency(new.unitPrice)) / \(new.unitOfMeasure)").font(.df(.headline)).monospacedDigit()
                Text([new.source, new.details].compactMap(\.self).joined(separator: " · ")).font(.df(.footnote)).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if let reason = new.reasoning { Text(reason).font(.df(.footnote)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
                Button("Usa il prezzo") {
                    model.updateItem(item.id, "Prezzo dell'assistente") { $0.unitPrice = new.unitPrice; $0.unit = new.unitOfMeasure }
                    close()
                }
                .buttonStyle(.glass)
            }
        }
        .font(.df(.callout))
        .padding(16)
        .frame(width: 340, alignment: .leading)
        .task {
            guard DataStore.shared.isLive else { return await showSample() }
            async let improved: Void = ask({ try await Assistant.improved(item.description) }) { text = $0 }
            async let suggested: Void = ask({ try await Assistant.suggestion(for: RichText.plain(item.description)) }) { price = $0 }
            _ = await (improved, suggested)
        }
    }

    @ViewBuilder
    private func part<Value, Content: View>(_ title: String, _ answer: Answer<Value>, waiting: String,
                                            @ViewBuilder _ content: (Value) -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            switch answer {
            case .waiting: HStack(spacing: 8) { ProgressView().controlSize(.small); Text(waiting).foregroundStyle(.secondary) }
            case .ready(let value): content(value)
            case .failed(let reason):
                Text("\(title) non disponibile").fontWeight(.medium)
                Text(reason).font(.df(.footnote)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
        .transition(.opacity)
    }

    private func ask<Value>(_ question: @MainActor () async throws -> Value, _ show: @MainActor (Answer<Value>) -> Void) async {
        let answer: Answer<Value>
        do { answer = .ready(try await question()) } catch is CancellationError { return } catch { answer = .failed(error.localizedDescription) }
        withAnimation(Motion.smooth) { show(answer) }
    }

    /// Nella dimostrazione il server non c'è.
    private func showSample() async {
        try? await Task.sleep(for: .milliseconds(900))
        let plain = RichText.plain(item.description).trimmingCharacters(in: .whitespacesAndNewlines)
        let sentence = plain.prefix(1).uppercased() + plain.dropFirst()
        let suffix = "materiali di consumo, pulizia e smaltimento compresi"
        withAnimation(Motion.smooth) {
            text = .ready(sentence.contains(suffix) ? sentence : "\(sentence), \(suffix)")
            price = model.pastItems.similar(to: plain, limit: 1).first.map {
                .ready(.init(unitOfMeasure: $0.unit, unitPrice: $0.price, shortLabel: nil, improvedDescription: nil, suggestedQuantity: nil,
                             confidence: "high", priceSource: "storico", priceRange: nil, reasoning: "L'hai già scritta per \($0.client ?? $0.code)."))
            } ?? .failed("Non ho voci simili nei preventivi passati.")
        }
    }
}
