import SwiftUI

/// Una voce, come oggi: descrizione sopra a tutta larghezza e numeri sotto,
/// allineati alle intestazioni; su schermi molto larghi tutto su una riga.
struct EditorItemRow: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let item: EditorItem
    let number: String
    let sectionID: String
    let countsInTotal: Bool
    let model: QuoteEditorModel
    let ui: EditorUI
    let focus: EditorFocus
    let metrics: EditorMetrics

    @State private var hovering = false
    @State private var showAssistant = false
    @State private var showPhotos = false
    @State private var savedToList = false

    private var isReadOnly: Bool { model.isReadOnly }
    private var isFocused: Bool { focus.wrappedValue?.itemID == item.id }
    private var showsTools: Bool { hovering || isFocused || showAssistant || showPhotos }

    var body: some View {
        Group {
            if metrics.oneLine {
                HStack(alignment: .top, spacing: metrics.gap) {
                    numberLabel
                    VStack(alignment: .leading, spacing: 4) {
                        description
                        if showsFormatBar { formatBar }
                    }
                    numbers
                    tools.frame(width: metrics.actions, alignment: .trailing)
                }
            } else {
                VStack(spacing: 4) {
                    HStack(alignment: .top, spacing: metrics.gap) {
                        numberLabel
                        description
                        tools
                    }
                    if showsFormatBar, !formatBarFits {
                        formatBar
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.leading, metrics.number + metrics.gap)
                    }
                    HStack(spacing: metrics.gap) {
                        // La barretta usa lo spazio vuoto a sinistra dei numeri:
                        // compare e sparisce senza spostare niente.
                        if showsFormatBar, formatBarFits {
                            formatBar.padding(.leading, metrics.number + metrics.gap)
                        }
                        Spacer(minLength: 0)
                        numbers
                    }
                }
            }
        }
        .padding(.horizontal, metrics.edge)
        .padding(.vertical, 8)
        .background(rowFill)
        .overlay(alignment: .top) { if !number.hasSuffix(".1") { Hairline() } }
        .contentShape(.rect)
        .onHover { hovering = $0 }
        .contextMenu { menuItems }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Voce \(number)")
        .id(item.id)
    }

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
            if !isReadOnly {
                Image(systemName: "line.3.horizontal")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.tertiary)
                    .opacity(showsTools ? 1 : 0)
                    .frame(width: 12)
                    .pointerStyle(.grabIdle)
                    .accessibilityHidden(true)
            }
            Text(number)
                .font(.system(size: 12.5, design: .monospaced))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .fixedSize()
        }
        .frame(width: metrics.number, height: metrics.rowHeight, alignment: .leading)
    }

    private var showsFormatBar: Bool { !isReadOnly && focus.wrappedValue == .item(item.id, .description) }
    private var formatBarFits: Bool { metrics.freeUnderText >= FormatBar.width }
    private var formatBar: some View { FormatBar(formatter: ui.formatter).transition(.opacity) }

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
                      text: model.binding(item: item.id, \.description, default: ""),
                      field: .item(item.id, .description), focus: focus, isReadOnly: isReadOnly,
                      formatter: ui.formatter, onSubmit: addBelow, onTab: tab)
            .font(.df(.body))
            .frame(minHeight: metrics.rowHeight)
    }

    @ViewBuilder
    private var numbers: some View {
        Group {
            unit
            NumberField(label: "Quantità", value: model.binding(item: item.id, \.quantity, default: 0),
                        field: .item(item.id, .quantity), focus: focus, isReadOnly: isReadOnly, onSubmit: addBelow)
                .frame(width: metrics.quantity)
            NumberField(label: "Prezzo", value: model.binding(item: item.id, \.unitPrice, default: 0),
                        field: .item(item.id, .price), focus: focus, isReadOnly: isReadOnly, onSubmit: addBelow)
                .frame(width: metrics.price)
            NumberField(label: "Sconto percentuale", value: model.binding(item: item.id, \.discount, default: 0),
                        field: .item(item.id, .discount), focus: focus, isReadOnly: isReadOnly, range: 0...100, onSubmit: addBelow)
                .frame(width: metrics.discount)
        }
        .font(.df(.callout))
        Money(item.total)
            .font(.df(.body).weight(.semibold))
            .foregroundStyle(countsInTotal ? .primary : .secondary)
            .minimumScaleFactor(0.8)
            .padding(.trailing, EditorMetrics.inset)
            .frame(width: metrics.total, height: metrics.rowHeight, alignment: .trailing)
            .accessibilityLabel("Totale della voce \(Format.currency(item.total))")
    }

    @ViewBuilder
    private var unit: some View {
        if isReadOnly {
            Text(item.unit)
                .frame(maxWidth: .infinity, alignment: .leading)
                .modifier(FieldBox(isFocused: false, isReadOnly: true))
                .frame(width: metrics.unit)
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
            .frame(width: metrics.unit)
            .accessibilityLabel("Unità di misura: \(item.unit)")
        }
    }

    // MARK: Azioni

    private var tools: some View {
        HStack(spacing: 2) {
            if !isReadOnly {
                Button { showAssistant = true } label: { Label("Migliora con l'assistente", systemImage: "sparkles") }
                    .buttonStyle(RowIconButtonStyle(tint: .purple))
                    .disabled(item.description.count < 3)
                    .help(item.description.count < 3 ? "Scrivi prima una descrizione" : "Migliora testo e prezzo con l'assistente")
                    .popover(isPresented: $showAssistant, arrowEdge: .bottom) {
                        ItemAssistant(item: item, model: model) { showAssistant = false }
                    }
                    .opacity(showsTools ? 1 : 0)
            }
            if !isReadOnly || item.photos > 0 {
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
                    .popover(isPresented: $showPhotos, arrowEdge: .bottom) {
                        PhotoGrid(count: item.photos, columns: 3, isReadOnly: isReadOnly) {
                            model.updateItem(item.id, "Aggiungi foto") { $0.photos += 1 }
                        } remove: {
                            model.updateItem(item.id, "Elimina foto") { $0.photos -= 1 }
                        }
                        .padding(14)
                        .frame(width: 290)
                    }
                    .opacity(showsTools || item.photos > 0 ? 1 : 0)
            }
            if !isReadOnly {
                Group {
                    Button { saveToList() } label: {
                        Label("Salva nel listino", systemImage: savedToList ? "bookmark.fill" : "bookmark")
                            .contentTransition(.symbolEffect(.replace))
                    }
                    .buttonStyle(RowIconButtonStyle(tint: savedToList ? .accentColor : .secondary))
                    .disabled(item.description.isEmpty)
                    .help("Salva nel listino")
                    Button { duplicate() } label: { Label("Duplica voce", systemImage: "plus.square.on.square") }
                        .buttonStyle(RowIconButtonStyle())
                        .help("Duplica (⌘D)")
                    Button { delete() } label: { Label("Elimina voce", systemImage: "trash") }
                        .buttonStyle(RowIconButtonStyle())
                        .help("Elimina (⌥⌘⌫)")
                }
                .opacity(showsTools ? 1 : 0)
            }
        }
        .frame(height: metrics.rowHeight)
        .animation(Motion.resolve(Motion.snappy, reduceMotion: reduceMotion), value: showsTools)
    }

    @ViewBuilder
    private var menuItems: some View {
        if !isReadOnly {
            Button("Nuova voce sotto", systemImage: "plus") { addBelow() }
            Button("Duplica", systemImage: "plus.square.on.square") { duplicate() }
            Button("Salva nel listino", systemImage: "bookmark") { saveToList() }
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

    private func saveToList() {
        animate { savedToList = true }
        ui.toast = "Voce \(number) salvata nel listino"
    }

    private func duplicate() {
        animate { if let id = model.duplicateItem(item.id) { ui.pendingFocus = .item(id, .description) } }
    }

    private func delete() {
        if isFocused { focus.wrappedValue = nil }
        animate { model.deleteItem(item.id) }
    }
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
    private var match: PriceListEntry? {
        let words = Set(RichText.plain(item.description).lowercased().split(whereSeparator: { !$0.isLetter }).filter { $0.count > 3 })
        let scored = SamplePriceList.entries.map { entry in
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
