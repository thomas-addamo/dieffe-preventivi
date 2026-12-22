import SwiftUI

/// Una sezione: testata con lettera, titolo e totale; nota; tabella delle voci.
struct EditorSectionCard: View, Equatable {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let section: EditorSection
    let isReadOnly: Bool
    /// Il campo in cui si sta scrivendo, se è di questa sezione.
    let focused: EditorField?
    /// Le voci accanto al cursore: con Tab ci si entra.
    let near: Set<String>
    let model: QuoteEditorModel
    let ui: EditorUI
    let focus: EditorFocus
    let metrics: EditorMetrics

    nonisolated static func == (a: Self, b: Self) -> Bool {
        a.section == b.section && a.isReadOnly == b.isReadOnly && a.focused == b.focused && a.near == b.near && a.metrics == b.metrics
    }

    private var collapsed: Bool { ui.collapsedSections.contains(section.id) }
    /// Blu come sul sito, viola per le opzionali.
    private var tint: Color { section.isOptional ? .purple : .accentColor }

    var body: some View {
        Column() {
            Column() {
                header
                if !collapsed {
                    Column() {
                        note
                        if section.lumpSum { lumpSum }
                        if !section.items.isEmpty { columnTitles }
                    }
                    .transition(.opacity)
                }
            }
            .makesRoom("top:\(section.id)", ui.drag)
            if !collapsed {
                Column() {
                    ForEach(section.items) { item in
                        NearbyRow(item: item, isFocused: focusedField(of: item) != nil, isReadOnly: isReadOnly,
                                  ui: ui, metrics: metrics) {
                            EditorItemRow(item: item, number: section.number(of: item), sectionID: section.id,
                                      countsInTotal: !section.lumpSum, isReadOnly: isReadOnly, focused: focusedField(of: item),
                                      model: model, ui: ui, focus: focus, metrics: metrics, isNear: near.contains(item.id))
                                .equatable()
                        }
                            .makesRoom("row:\(item.id)", ui.drag)
                            .id(item.id)
                            .transition(.opacity.combined(with: .move(edge: .top)))
                        if !isReadOnly, let hint = model.priceHints[item.id] {
                            PriceHintRow(hint: hint, itemID: item.id, model: model, metrics: metrics)
                                .transition(.opacity.combined(with: .move(edge: .top)))
                        }
                    }
                    Column() {
                        if section.items.isEmpty { empty }
                        if !isReadOnly { footer }
                    }
                    .makesRoom("foot:\(section.id)", ui.drag)
                }
                .transition(.opacity)
            }
        }
        .sectionCard(section.id, ui.drag)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Sezione \(section.code), \(section.title)")
    }

    private func focusedField(of item: EditorItem) -> EditorField.ItemField? {
        if case .item(item.id, let field) = focused { field } else { nil }
    }

    private func animate(_ change: () -> Void) {
        withAnimation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion), change)
    }

    // MARK: Testata

    private var header: some View {
        HStack(spacing: metrics.gap) {
            HStack(spacing: 2) {
                if !isReadOnly {
                    Image(systemName: "line.3.horizontal")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.tertiary)
                        .frame(width: 14)
                        .frame(maxHeight: .infinity)
                        .contentShape(.rect)
                        .pointerStyle(.grabIdle)
                        .dragHandle(.section, section.id, model: model, ui: ui)
                        .help("Trascina per spostare la sezione")
                        .accessibilityHidden(true)
                }
                InlineTextField(label: "Codice della sezione", placeholder: "A", text: code, field: .sectionCode(section.id),
                                focus: focus, isReadOnly: isReadOnly, horizontal: 4)
                    .font(.system(size: 15, weight: .bold, design: .monospaced))
                    .foregroundStyle(tint)
                    .multilineTextAlignment(.center)
            }
            .frame(width: metrics.number)

            InlineTextField(label: "Titolo della sezione", placeholder: "Titolo della sezione",
                            text: model.binding(section: section, \.title),
                            field: .sectionTitle(section.id), focus: focus, isReadOnly: isReadOnly) {
                // Sezione appena nata: Invio porta alla prima voce.
                guard section.items.isEmpty else { return }
                animate { ui.pendingFocus = .item(model.addItem(to: section.id), .description) }
            }
            .font(.df(.headline))

            if section.isOptional {
                TagLabel(text: "Opzionale", color: .purple)
                Toggle("Includi nel totale", isOn: included)
                    .toggleStyle(.checkbox)
                    .font(.df(.footnote))
                    .fixedSize()
                    .disabled(isReadOnly)
                    .labelsVisibility(metrics.tight ? .hidden : .visible)
                    .help("Includi nel totale")
            }
            if section.lumpSum { TagLabel(text: "A corpo", color: .orange) }
            if collapsed {
                Text(Format.count(section.items.count, "voce", "voci"))
                    .font(.df(.footnote))
                    .foregroundStyle(.secondary)
                    .fixedSize()
            }

            Money(section.total)
                .font(.df(.headline))
                .foregroundStyle(section.isOptional && !section.isOptionalIncluded ? .secondary : .primary)
                .fixedSize()
                .padding(.leading, 4)

            if !isReadOnly { menu }

            Button { toggleCollapsed() } label: {
                Label(collapsed ? "Apri la sezione" : "Chiudi la sezione", systemImage: "chevron.up")
                    .rotationEffect(.degrees(collapsed ? 180 : 0))
            }
            .buttonStyle(RowIconButtonStyle())
            .help(collapsed ? "Apri la sezione" : "Chiudi la sezione")
        }
        .padding(.leading, metrics.edge)
        .padding(.trailing, 8)
        .frame(minHeight: 46)
        .background {
            // La testata si prende dove non c'è un campo.
            // Gli angoli sono suoi: una maschera su tutta la sezione rallentava lo scorrimento.
            let radius = Theme.cardRadius, bottom = collapsed ? radius : 0
            let empty = UnevenRoundedRectangle(topLeadingRadius: radius, bottomLeadingRadius: bottom,
                                               bottomTrailingRadius: bottom, topTrailingRadius: radius, style: .continuous)
                .fill(tint.opacity(0.075)).contentShape(.rect)
            if isReadOnly { empty } else { empty.dragHandle(.section, section.id, model: model, ui: ui) }
        }
        .overlay(alignment: .bottom) { if !collapsed { Hairline() } }
        .contextMenu { if !isReadOnly { menuItems } }
    }

    /// Massimo tre lettere maiuscole, come sul sito.
    private var code: Binding<String> {
        let raw = model.binding(section: section, \.code)
        return Binding { raw.wrappedValue } set: { raw.wrappedValue = String($0.uppercased().prefix(3)) }
    }

    private var included: Binding<Bool> {
        Binding { section.isOptionalIncluded } set: { value in
            model.updateSection(section.id, "Includi nel totale") { $0.isOptionalIncluded = value }
        }
    }

    private func toggleCollapsed() {
        animate {
            if collapsed { ui.collapsedSections.remove(section.id) } else { ui.collapsedSections.insert(section.id) }
        }
    }

    private var menu: some View {
        Menu { menuItems } label: { Label("Altre azioni", systemImage: "ellipsis") }
            .menuStyle(.button)
            .buttonStyle(RowIconButtonStyle())
            .menuIndicator(.hidden)
            .fixedSize()
            .help("Altre azioni della sezione")
    }

    @ViewBuilder
    private var menuItems: some View {
        Button(section.isOptional ? "Rimuovi opzionale" : "Segna come opzionale", systemImage: "checkmark.square") {
            animate { model.setOptional(section.id, !section.isOptional) }
        }
        Button(section.lumpSum ? "Rimuovi prezzo a corpo" : "Prezzo a corpo sezione", systemImage: "eurosign.circle") {
            animate {
                model.updateSection(section.id, "Prezzo a corpo") {
                    // Si parte dalla somma delle voci, come sul sito.
                    $0.lumpSumPrice = $0.lumpSum ? 0 : $0.items.reduce(0) { $0 + $1.total }
                    $0.lumpSum.toggle()
                }
            }
        }
        Divider()
        Button("Sposta su", systemImage: "arrow.up") { animate { model.nudgeSection(section.id, by: -1) } }
            .disabled(!model.canNudgeSection(section.id, by: -1))
        Button("Sposta giù", systemImage: "arrow.down") { animate { model.nudgeSection(section.id, by: 1) } }
            .disabled(!model.canNudgeSection(section.id, by: 1))
        Divider()
        Button("Elimina sezione", systemImage: "trash", role: .destructive) {
            if section.items.isEmpty { animate { model.deleteSection(section.id) } } else { ui.sectionToDelete = section.id }
        }
    }

    // MARK: Nota e prezzo a corpo

    @ViewBuilder
    private var note: some View {
        if !isReadOnly || !section.note.isEmpty {
            InlineTextField(label: "Nota della sezione", placeholder: "Aggiungi una nota alla sezione",
                            text: model.binding(section: section, \.note),
                            field: .sectionNote(section.id), focus: focus, isReadOnly: isReadOnly,
                            multiline: true, returnBreaksLine: true)
                .font(.df(.callout).italic(!section.note.isEmpty))
                .foregroundStyle(.secondary)
                .padding(.leading, metrics.textLeading)
                .padding(.trailing, metrics.edge)
                .padding(.vertical, 4)
                .overlay(alignment: .bottom) { Hairline() }
        }
    }

    private var lumpSum: some View {
        HStack(spacing: 12) {
            Text("Prezzo a corpo (€)")
                .font(.df(.callout).weight(.medium))
                .foregroundStyle(.orange)
                .fixedSize()
            NumberField(label: "Prezzo a corpo della sezione",
                        value: model.binding(section: section, \.lumpSumPrice),
                        field: .lumpSum(section.id), focus: focus, isReadOnly: isReadOnly)
                .font(.df(.body))
                .frame(width: 120)
            Text("Le voci descrivono i lavori: i loro prezzi non contano nel totale.")
                .font(.df(.footnote))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.leading, metrics.textLeading + EditorMetrics.inset)
        .padding(.trailing, metrics.edge)
        .padding(.vertical, 8)
        .background(Color.orange.opacity(0.07))
        .overlay(alignment: .bottom) { Hairline() }
    }

    // MARK: Intestazioni delle colonne

    private var columnTitles: some View {
        HStack(spacing: metrics.gap) {
            Text("N.")
                .frame(width: metrics.number, alignment: .leading)
            Text(metrics.tight ? "" : "Descrizione")
                .padding(.leading, EditorMetrics.inset)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text("U.M.")
                .padding(.leading, EditorMetrics.inset)
                .frame(width: metrics.unit, alignment: .leading)
            Text("Qtà").columnNumber(metrics.quantity)
            Text("Prezzo").columnNumber(metrics.price)
            Text("Sc.%").columnNumber(metrics.discount)
            Text("Totale").columnNumber(metrics.total)
            if metrics.oneLine { Color.clear.frame(width: metrics.actions, height: 1) }
        }
        .font(.df(.caption).weight(.medium))
        .foregroundStyle(.secondary)
        .lineLimit(1)
        .padding(.horizontal, metrics.edge)
        .frame(height: 28)
        .background(.primary.opacity(0.025))
        .overlay(alignment: .bottom) { Hairline() }
        .accessibilityHidden(true)
    }

    // MARK: In fondo

    private var empty: some View {
        Text(isReadOnly ? "Nessuna voce." : "Nessuna voce: aggiungine una qui sotto o prendila dai preventivi passati.")
            .font(.df(.callout))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, metrics.textLeading + EditorMetrics.inset)
            .padding(.vertical, 14)
    }

    private var footer: some View {
        HStack(spacing: 4) {
            FooterButton(title: "Aggiungi voce", symbol: "plus") {
                animate {
                    let id = model.addItem(to: section.id)
                    ui.pendingFocus = .item(id, .description)
                }
            }
            FooterButton(title: "Dai preventivi passati", symbol: "clock.arrow.circlepath") { ui.pastSection = section.id }
                .help("Cerca le voci già scritte (⌘L)")
                .roundPopover(isPresented: Binding(get: { ui.pastSection == section.id },
                                              set: { if !$0 { ui.pastSection = nil } })) {
                    PastItemPicker(entries: model.pastItems) { entry in
                        animate {
                            let id = model.addItem(to: section.id, after: nil,
                                                   EditorItem(id: UUID().uuidString, description: entry.description,
                                                              unit: entry.unit, quantity: 1, unitPrice: entry.price))
                            ui.pastSection = nil
                            ui.pendingFocus = .item(id, .quantity)
                        }
                    }
                }
            Spacer(minLength: 0)
        }
        // Il testo dei pulsanti parte dalla colonna della descrizione.
        .padding(.leading, metrics.textLeading)
        .padding(.trailing, metrics.edge)
        .padding(.vertical, 6)
        .overlay(alignment: .top) { Hairline() }
        .id("footer-\(section.id)")
    }
}

private struct FooterButton: View {
    let title: String
    let symbol: String
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: symbol).font(.system(size: 12, weight: .medium))
                Text(title)
            }
            .font(.df(.callout))
            .foregroundStyle(hovering ? .primary : .secondary)
            .padding(.horizontal, EditorMetrics.inset)
            .frame(height: 28)
            .background(.primary.opacity(hovering ? 0.07 : 0), in: .capsule)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}

struct Hairline: View {
    var body: some View { Rectangle().fill(Theme.hairline).frame(height: 0.5) }
}

private extension View {
    /// Intestazione di una colonna di numeri: finisce dove finiscono le cifre.
    func columnNumber(_ width: CGFloat) -> some View {
        padding(.trailing, EditorMetrics.inset).frame(width: width, alignment: .trailing)
    }
}

// MARK: - Preventivi passati

/// Ricerca fra le voci già scritte: si scrive, frecce per scegliere, Invio per aggiungere.
struct PastItemPicker: View {
    let entries: [PastItem]
    let pick: (PastItem) -> Void
    @State private var search = ""
    @State private var highlighted = 0
    @FocusState private var focused: Bool

    private var matches: [PastItem] { entries.matching(search) }

    var body: some View {
        VStack(spacing: 0) {
            PopoverSearchField(prompt: "Cerca una lavorazione, un cliente o un codice", text: $search, isFocused: $focused)
                .onKeyPress(.downArrow) { highlighted = min(highlighted + 1, max(matches.count - 1, 0)); return .handled }
                .onKeyPress(.upArrow) { highlighted = max(highlighted - 1, 0); return .handled }
                .onSubmit { if matches.indices.contains(highlighted) { pick(matches[highlighted]) } }
            Divider()
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 2) {
                        ForEach(Array(matches.enumerated()), id: \.element.id) { index, entry in
                            PopoverRow(isHighlighted: index == highlighted) { pick(entry) } onHover: { highlighted = index } label: {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(entry.text).lineLimit(2).multilineTextAlignment(.leading)
                                    Text(entry.origin)
                                        .font(.df(.caption)).opacity(0.75)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.trailing, 12)
                                Text("\(Format.currency(entry.price)) / \(entry.unit)").monospacedDigit().fixedSize()
                            }
                            .id(entry.id)
                        }
                    }
                }
                .contentMargins(8, for: .scrollContent)
                .onChange(of: highlighted) { if matches.indices.contains(highlighted) { proxy.scrollTo(matches[highlighted].id) } }
            }
            .frame(height: 356)
            .clipped()
            .overlay {
                if matches.isEmpty {
                    Text(entries.isEmpty ? "Le voci dei tuoi preventivi compariranno qui." : "Nessuna voce per «\(search)»").font(.df(.callout)).foregroundStyle(.secondary)
                }
            }
        }
        .frame(width: 580)
        .onAppear { focused = true }
        .onChange(of: search) { highlighted = 0 }
    }
}
