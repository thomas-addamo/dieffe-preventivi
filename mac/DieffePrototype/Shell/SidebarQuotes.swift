import SwiftUI

/// L'elenco dei preventivi dentro la barra laterale, come nell'app di oggi
/// (`Sidebar.tsx`, «Pannello 2»): la freccia accanto a «Preventivi» lo fa
/// entrare da destra al posto del menu, «‹ Preventivi» torna indietro.
///
/// Righe di sistema, quindi selezione, frecce e VoiceOver sono quelli del Mac.
/// Invio nella ricerca apre il primo risultato, ↓ passa all'elenco, ← ed Esc
/// tornano al menu.
struct SidebarQuotes: View {
    private enum Field { case search, list }

    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var search = ""
    @State private var opened: Set<String> = []
    @FocusState private var focus: Field?
    @State private var pick: KeepsFocus<Field>.Pick?
    let close: () -> Void

    var body: some View {
        let groups = QuoteGroup.make(model.quotes, search: search, status: nil, client: nil, sort: .recent)

        ScrollViewReader { scroll in
            List(selection: Binding { model.selection } set: { choose($0, from: .list) }) {
                ForEach(rows(groups)) { row in
                    SidebarQuoteRow(row: row, toggle: { toggle(row.id) })
                        .tag(SidebarItem.quote(row.id))
                }
            }
            .listStyle(.sidebar)
            .font(.df(.body))
            .focused($focus, equals: .list)
            .overlay { if groups.isEmpty { empty } }
            .safeAreaBar(edge: .top, spacing: 0) {
                SideListTop(title: "Preventivi", count: groups.count, prompt: "Cerca preventivo", search: $search,
                            focus: $focus, field: .search, close: close,
                            submit: { if let first = groups.first { choose(.quote(first.id), from: .search) } },
                            moveDown: { focus = .list })
            }
            .modifier(KeepsFocus(focus: $focus, pick: pick))
            .onKeyPress(.leftArrow) { focus == .list ? leave() : .ignored }
            .onExitCommand { if search.isEmpty { close() } else { search = "" } }
            .onAppear {
                // Si apre sul preventivo che si sta guardando.
                if case .quote(let id) = model.selection { scroll.scrollTo(id, anchor: .center) }
                focus = .list
            }
        }
    }

    private var empty: some View {
        Text(model.quotes.isEmpty ? "Nessun preventivo" : "Nessun risultato")
            .font(.df(.callout))
            .foregroundStyle(.secondary)
    }

    // MARK: Righe

    /// Preventivi e, sotto quelli aperti, i loro lavori extra. Il gruppo del
    /// lavoro extra che si sta guardando è sempre aperto.
    private func rows(_ groups: [QuoteGroup]) -> [SidebarQuoteRow.Row] {
        groups.flatMap { group -> [SidebarQuoteRow.Row] in
            let isOpen = opened.contains(group.id) || group.extras.contains { model.selection == .quote($0.id) }
            let parent = SidebarQuoteRow.Row(quote: group.quote, isChild: false, extras: group.extras.count, isOpen: isOpen)
            return [parent] + (isOpen ? group.extras.map { .init(quote: $0, isChild: true, extras: 0, isOpen: false) } : [])
        }
    }

    private func toggle(_ id: String) {
        withAnimation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion)) {
            if opened.remove(id) == nil { opened.insert(id) }
        }
    }

    private func choose(_ item: SidebarItem?, from field: Field) {
        guard let item else { return }
        pick = .init(field: field)
        model.selection = item
    }

    private func leave() -> KeyPress.Result {
        close()
        return .handled
    }
}

/// La testa degli elenchi laterali: «‹ Preventivi», quanti sono, la ricerca.
struct SideListTop<Field: Hashable>: View {
    let title: String
    let count: Int
    let prompt: String
    @Binding var search: String
    let focus: FocusState<Field?>.Binding
    let field: Field
    let close: () -> Void
    let submit: () -> Void
    let moveDown: () -> Void

    var body: some View {
        VStack(spacing: 6) {
            SidebarActionRow(help: "Torna al menu (Esc)", action: close) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.secondary)
            } title: {
                Text(title).font(.df(.body).weight(.semibold))
            } trailing: {
                Text(count, format: .number)
                    .font(.df(.callout))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            .accessibilityLabel("Torna al menu")
            searchField
        }
        .padding(.top, 2)
        .padding(.bottom, 8)
    }

    private var searchField: some View {
        HStack(spacing: SidebarMetrics.iconTextSpacing) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 12.5))
                .foregroundStyle(.secondary)
                .frame(width: SidebarMetrics.iconColumn)
                .accessibilityHidden(true)
            TextField(prompt, text: $search)
                .textFieldStyle(.plain)
                .font(.df(.callout))
                .focused(focus, equals: field)
                .onSubmit(submit)
                .onKeyPress(.downArrow) { moveDown(); return .handled }
            if !search.isEmpty {
                Button { search = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
                .help("Cancella la ricerca")
                .accessibilityLabel("Cancella la ricerca")
            }
        }
        .padding(.leading, SidebarMetrics.iconLeading - SidebarMetrics.highlightInset)
        .padding(.trailing, 8)
        .frame(height: 30)
        .background(.primary.opacity(0.06), in: .rect(cornerRadius: SidebarMetrics.highlightRadius))
        .contentShape(.rect)
        .onTapGesture { focus.wrappedValue = field }
        .padding(.horizontal, SidebarMetrics.highlightInset)
    }
}

/// Aprendo un preventivo il Mac sposta da solo il cursore in un campo della
/// pagina nuova (anche mezzo secondo dopo), e le frecce smettono di muoversi
/// nell'elenco. Se la scelta è partita da qui, il cursore resta qui: a meno che
/// nel frattempo si clicchi altrove.
struct KeepsFocus<Field: Hashable>: ViewModifier {
    struct Pick {
        let field: Field
        let time = ProcessInfo.processInfo.systemUptime
    }

    let focus: FocusState<Field?>.Binding
    let pick: Pick?

    func body(content: Content) -> some View {
        content.onChange(of: focus.wrappedValue) { _, now in
            guard now == nil, let pick, ProcessInfo.processInfo.systemUptime - pick.time < 1 else { return }
            if let event = NSApp.currentEvent, event.type == .leftMouseDown, event.timestamp > pick.time { return }
            focus.wrappedValue = pick.field
        }
    }
}

private struct SidebarQuoteRow: View {
    struct Row: Identifiable {
        let quote: QuoteSummary
        let isChild: Bool
        let extras: Int
        let isOpen: Bool
        var id: String { quote.id }
    }

    let row: Row
    let toggle: () -> Void

    private var quote: QuoteSummary { row.quote }
    private var title: String {
        row.isChild ? "Extra \(quote.code.split(separator: "-").last ?? "")" : quote.title
    }
    private var detail: String {
        row.isChild ? quote.title : "\(quote.clientName ?? "Nessun cliente") · \(quote.code)"
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: SidebarMetrics.iconTextSpacing) {
            StatusDot(status: quote.status)
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 6) {
                    Text(title).lineLimit(1)
                    Spacer(minLength: 0)
                    if row.extras > 0 { extrasButton }
                }
                Text(detail)
                    .font(.df(size: 12, relativeTo: .caption))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .padding(.leading, row.isChild ? 16 : 0)
        .padding(.vertical, 3)
        .help("\(quote.code) · \(quote.title)\n\(quote.clientName ?? "Nessun cliente") · \(quote.status.label)")
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title), \(detail), \(quote.status.label)")
        .accessibilityActions {
            if row.extras > 0 { Button(row.isOpen ? "Nascondi lavori extra" : "Mostra lavori extra", action: toggle) }
        }
        .contextMenu { SidebarQuoteMenu(quote: quote) }
    }

    private var extrasButton: some View {
        Button(action: toggle) {
            HStack(spacing: 2) {
                Text("+\(row.extras)").monospacedDigit()
                Image(systemName: "chevron.down")
                    .font(.system(size: 8, weight: .bold))
                    .rotationEffect(.degrees(row.isOpen ? 180 : 0))
            }
            .font(.df(size: 11, weight: .semibold, relativeTo: .caption))
            .modifier(ExtrasTint())
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .help(row.isOpen ? "Nascondi lavori extra" : "Mostra lavori extra")
    }
}

/// Arancio come nel resto dell'app; bianco sulla riga accesa in blu.
private struct ExtrasTint: ViewModifier {
    @Environment(\.backgroundProminence) private var prominence

    func body(content: Content) -> some View {
        let color: Color = prominence == .increased ? .white : .orange
        content
            .foregroundStyle(color)
            .padding(.horizontal, 6)
            .frame(height: 17)
            .background(color.opacity(0.16), in: .capsule)
    }
}

/// Pallino del colore dello stato, nella colonna delle icone. Sulla riga accesa
/// in blu il colore si perderebbe: diventa bianco.
struct StatusDot: View {
    let status: QuoteStatus
    @Environment(\.backgroundProminence) private var prominence

    var body: some View {
        Circle()
            .fill(prominence == .increased ? AnyShapeStyle(.white) : AnyShapeStyle(status.color.gradient))
            .frame(width: 7, height: 7)
            .frame(width: SidebarMetrics.iconColumn)
            .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 4.5 }
            .accessibilityHidden(true)
    }
}

/// Clic destro su un preventivo della barra laterale.
struct SidebarQuoteMenu: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openWindow) private var openWindow
    let quote: QuoteSummary

    var body: some View {
        Button("Apri", systemImage: "doc.text") { model.selection = .quote(quote.id) }
        Button("Apri in una nuova scheda", systemImage: "plus.rectangle.on.rectangle") {
            openWindow(id: "main", value: quote.id)
        }
        Button("Copia codice", systemImage: "doc.on.doc") {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(quote.code, forType: .string)
        }
    }
}
