import SwiftUI

/// La pagina Cestino (PROGETTO.md §7.12), come oggi: un elenco con quando è stato
/// eliminato e quanti giorni restano, e in ogni riga Ripristina ed Elimina.
///
///     ⏱ Dopo 30 giorni si eliminano da soli. Ripristinati tornano come bozza.     (Svuota il cestino…)
///     ┌──────────────────────────────────────────────────────────────────────────────────────┐
///     │ ▣ P-2026-109                         Eliminato il            Restano                  │
///     │   Rifacimento tetto…                 20 dic 2026, 10:32      28 giorni  (Ripristina) 🗑 │
struct TrashScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var list = QuoteListSelection()
    @State private var deleteRequest: Set<String>?
    @State private var openRequest: String?
    @State private var message: String?
    @State private var width: CGFloat = 1000
    @FocusState private var listFocused: Bool

    private var search: String { model.searchText.trimmingCharacters(in: .whitespaces) }
    private var compact: Bool { width < 760 }
    private var smooth: Animation { Motion.resolve(Motion.smooth, reduceMotion: reduceMotion) }

    var body: some View {
        let items = model.store.trash.filter { $0.matches(search) }
        let order = items.map(\.id)
        ScrollViewReader { proxy in
            ScrollView {
                Group {
                    if items.isEmpty { emptyState } else { rows(items, order: order) }
                }
                .padding(.horizontal, Theme.pageMargin)
                .padding(.top, 10)
                .padding(.bottom, list.ids.isEmpty ? 32 : 96)
                .animation(smooth, value: order)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
                .pageEntrance()
            }
            .scrollEdgeEffectStyle(.soft, for: .top)
            .focusable()
            .focusEffectDisabled()
            .focused($listFocused)
            .modifier(QuoteListKeyboard(list: $list, order: order, scroll: proxy, open: { openRequest = $0 }) {
                if model.isAdmin { deleteRequest = $0 }
            })
        }
        .safeAreaBar(edge: .top) {
            if !model.store.trash.isEmpty {
                bar.padding(.horizontal, Theme.pageMargin).padding(.vertical, 10)
            }
        }
        .overlay(alignment: .bottom) {
            TrashBar(ids: list.ids, canDelete: model.isAdmin,
                     clear: { withAnimation(Motion.resolve(Motion.glass, reduceMotion: reduceMotion)) { list.clear() } },
                     restore: { restore(list.ids) }, delete: { deleteRequest = list.ids })
                .padding(.bottom, 20)
        }
        .onAppear { listFocused = true }
        .onChange(of: order) { _, order in
            guard !list.ids.isSubset(of: order) else { return }
            withAnimation(Motion.resolve(Motion.glass, reduceMotion: reduceMotion)) { list.keep(Set(order)) }
        }
        .modifier(DeleteForeverAlert(request: $deleteRequest) { ids in
            let count = model.doomedFamily(ids).count
            withAnimation(smooth) {
                model.deleteForever(ids)
                message = count == 1 ? "Eliminato definitivamente" : "\(count) elementi eliminati definitivamente"
            }
        })
        .alert("«\(item(openRequest)?.quote.title ?? "")» è nel cestino",
               isPresented: Binding(get: { openRequest != nil }, set: { if !$0 { openRequest = nil } }), presenting: openRequest) { id in
            Button("Ripristina e apri") {
                model.restoreFromTrash([id])
                model.openQuote(id)
            }
            Button("Annulla", role: .cancel) {}
        } message: { _ in
            Text("Per aprirlo bisogna prima ripristinarlo. Torna in Preventivi come bozza.")
        }
        .toast($message)
    }

    private func item(_ id: String?) -> TrashedQuote? { model.store.trash.first { $0.id == id } }

    private var bar: some View {
        HStack(spacing: 12) {
            Label {
                Text("Dopo 30 giorni si eliminano da soli. Quelli ripristinati tornano in Preventivi come bozza.")
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: "clock.arrow.circlepath")
            }
            .font(.df(.callout))
            .foregroundStyle(.secondary)
            Spacer(minLength: 8)
            if model.isAdmin {
                Button("Svuota il cestino…", systemImage: "trash.slash") { deleteRequest = Set(model.store.trash.map(\.id)) }
                    .buttonStyle(.glass)
                    .barControls()
                    .fixedSize()
                    .help("Elimina definitivamente tutto quello che c'è qui")
            }
        }
    }

    // MARK: Elenco

    private func rows(_ items: [TrashedQuote], order: [String]) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                let next = index + 1 < items.count ? items[index + 1].id : nil
                let isSelected = list.ids.contains(item.id)
                RowShell(isSelected: isSelected) {
                    TrashRow(item: item, isSelected: isSelected, compact: compact, canDelete: model.isAdmin,
                             restore: { restore([item.id]) }, delete: { deleteRequest = [item.id] })
                }
                .id(item.id)
                .onTapGesture { click(item.id, in: order) }
                .contextMenu { menu(item) }
                .accessibilityAction { withAnimation(Motion.snappy) { list.toggle(item.id) } }
                .accessibilityAction(named: "Ripristina") { restore([item.id]) }
                .transition(.opacity)
                if let next {
                    Divider().padding(.leading, 57).padding(.trailing, 12)
                        .opacity(isSelected || list.ids.contains(next) ? 0 : 1)
                }
            }
        }
        .listCard()
    }

    @ViewBuilder
    private func menu(_ item: TrashedQuote) -> some View {
        let targets = list.ids.contains(item.id) && list.ids.count > 1 ? list.ids : [item.id]
        Button(targets.count == 1 ? "Ripristina" : "Ripristina \(targets.count) elementi", systemImage: "arrow.uturn.backward") { restore(targets) }
        if model.isAdmin {
            Divider()
            Button(targets.count == 1 ? "Elimina definitivamente…" : "Elimina definitivamente \(targets.count) elementi…",
                   systemImage: "trash", role: .destructive) { deleteRequest = targets }
        }
    }

    private func click(_ id: String, in order: [String]) {
        listFocused = true
        let event = NSApp.currentEvent
        if (event?.clickCount ?? 1) >= 2 { openRequest = id; return }
        withAnimation(Motion.resolve(Motion.snappy, reduceMotion: reduceMotion)) {
            list.click(id, in: order, flags: event?.modifierFlags ?? [])
        }
    }

    private func restore(_ ids: Set<String>) {
        let all = model.restoredFamily(ids)
        let together = all.subtracting(ids).compactMap { item($0)?.quote }
        let place = item(all.first)?.quote.isExtra == true ? "Lavori extra" : "Preventivi"
        withAnimation(smooth) {
            model.restoreFromTrash(ids)
            message = if together.contains(where: { !$0.isExtra }) {
                "Ripristinato insieme al suo preventivo"
            } else if !together.isEmpty, ids.count == 1 {
                "Ripristinato con \(together.count == 1 ? "il suo lavoro extra" : "i suoi \(together.count) lavori extra")"
            } else {
                all.count == 1 ? "Ripristinato: è di nuovo in \(place)"
                    : "\(all.count) elementi ripristinati"
            }
        }
    }

    @ViewBuilder
    private var emptyState: some View {
        Group {
            if search.isEmpty {
                ContentUnavailableView {
                    Label("Il cestino è vuoto", systemImage: "trash")
                } description: {
                    Text("I preventivi che elimini restano qui per 30 giorni, poi spariscono da soli.")
                }
            } else {
                ContentUnavailableView.search(text: search)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 60)
    }
}

// MARK: - Riga

private struct TrashRow: View {
    let item: TrashedQuote
    let isSelected: Bool
    let compact: Bool
    let canDelete: Bool
    let restore: () -> Void
    let delete: () -> Void

    private static let when: Date.FormatStyle = .dateTime.day().month(.abbreviated).year().hour().minute().locale(Locale(identifier: "it_IT"))

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: isSelected ? "checkmark" : item.quote.isExtra ? "doc.badge.plus" : "doc.text")
                .font(.system(size: isSelected ? 13 : 15, weight: isSelected ? .bold : .medium))
                .contentTransition(.symbolEffect(.replace))
                .foregroundStyle(isSelected ? Color.white : .secondary)
                .frame(width: QuoteRowMetrics.icon, height: QuoteRowMetrics.icon)
                .background(isSelected ? Color.accentColor : .primary.opacity(0.07), in: .rect(cornerRadius: 9))
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(item.quote.code)
                        .font(.system(size: 12.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.secondary)
                    if item.quote.isExtra { TagLabel(text: "Extra", color: .orange) }
                }
                Text(item.quote.title).font(.df(.body).weight(.semibold)).lineLimit(1)
                HStack(spacing: 8) {
                    Label(item.quote.clientName ?? "Nessun cliente", systemImage: "person").lineLimit(1)
                    if compact { Text("· \(Format.date(item.deletedAt))").monospacedDigit().lineLimit(1) }
                }
                .font(.df(.callout))
                .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if !compact {
                column("Eliminato il", item.deletedAt.formatted(Self.when), .primary).frame(width: 168, alignment: .leading)
            }
            column(item.daysLeft == 1 ? "Resta" : "Restano", Format.count(item.daysLeft, "giorno", "giorni"), item.isUrgent ? .red : .primary)
                .frame(width: 76, alignment: .leading)
            HStack(spacing: 6) {
                Button("Ripristina", systemImage: "arrow.uturn.backward", action: restore)
                    .buttonStyle(.glass)
                    .barControls()
                    .fixedSize()
                    .help("Rimetti in \(item.quote.isExtra ? "Lavori extra" : "Preventivi")")
                if canDelete {
                    Button("Elimina definitivamente", systemImage: "trash", action: delete)
                        .buttonStyle(RowIconButtonStyle(tint: .red))
                        .help("Elimina definitivamente")
                }
            }
        }
        .padding(.vertical, 8)
        .padding(.leading, 7)
        .padding(.trailing, 10)
        .contentShape(.rect)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func column(_ title: String, _ value: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title).font(.df(.footnote)).foregroundStyle(.secondary)
            Text(value).font(.df(.callout).weight(.medium)).monospacedDigit().foregroundStyle(color).lineLimit(1)
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Barra e conferma

/// Come la barra degli elenchi dei preventivi: sale quando si seleziona qualcosa.
private struct TrashBar: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let ids: Set<String>
    let canDelete: Bool
    let clear: () -> Void
    let restore: () -> Void
    let delete: () -> Void

    var body: some View {
        GlassEffectContainer(spacing: 10) {
            if !ids.isEmpty {
                HStack(spacing: 10) {
                    HStack(spacing: 14) {
                        Button("Togli la selezione", systemImage: "xmark", action: clear)
                            .labelStyle(.iconOnly)
                            .font(.system(size: 11, weight: .bold))
                            .frame(width: 22, height: 22)
                            .contentShape(.circle)
                            .buttonStyle(.plain)
                            .foregroundStyle(.secondary)
                            .help("Togli la selezione (Esc)")
                        Text(ids.count == 1 ? "1 selezionato" : "\(ids.count) selezionati")
                            .font(.df(.callout).weight(.semibold))
                            .monospacedDigit()
                            .contentTransition(.numericText(value: Double(ids.count)))
                    }
                    .padding(.leading, 10)
                    .padding(.trailing, 16)
                    .frame(height: 40)
                    .glassEffect(.regular, in: .capsule)
                    Button(action: restore) {
                        Label("Ripristina", systemImage: "arrow.uturn.backward")
                            .font(.df(.callout).weight(.medium))
                            .padding(.horizontal, 16)
                            .frame(height: 40)
                            .contentShape(.capsule)
                    }
                    .buttonStyle(.plain)
                    .glassEffect(.regular.interactive(), in: .capsule)
                    if canDelete {
                        Button(action: delete) {
                            Image(systemName: "trash")
                                .font(.system(size: 14, weight: .semibold))
                                .frame(width: 40, height: 40)
                                .contentShape(.circle)
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(.white)
                        .glassEffect(.regular.tint(.red).interactive(), in: .circle)
                        .help("Elimina definitivamente (⌫)")
                        .accessibilityLabel("Elimina definitivamente")
                    }
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(Motion.resolve(Motion.glass, reduceMotion: reduceMotion), value: ids)
    }
}

/// La conferma, con le parole di oggi: da qui non si torna indietro.
private struct DeleteForeverAlert: ViewModifier {
    @Environment(AppModel.self) private var model
    @Binding var request: Set<String>?
    let delete: (Set<String>) -> Void

    func body(content: Content) -> some View {
        content.alert(title, isPresented: Binding(get: { request != nil }, set: { if !$0 { request = nil } }), presenting: request) { ids in
            Button("Elimina definitivamente", role: .destructive) { delete(ids) }
            Button("Annulla", role: .cancel) {}
        } message: { ids in
            let extras = model.doomedFamily(ids).count - ids.count
            Text("Questa azione non può essere annullata: il contenuto e le foto vengono eliminati per sempre."
                + (extras == 0 ? "" : extras == 1 ? " Insieme va via anche il suo lavoro extra che è nel cestino."
                    : " Insieme vanno via anche i \(extras) lavori extra che sono nel cestino."))
        }
    }

    private var title: String {
        guard let ids = request else { return "" }
        if ids.count == 1, let item = model.store.trash.first(where: { $0.id == ids.first }) {
            return "Eliminare per sempre «\(item.quote.title)»?"
        }
        return ids.count == model.store.trash.count ? "Svuotare il cestino?" : "Eliminare per sempre \(ids.count) elementi?"
    }
}
