import SwiftUI

// I pezzi in comune tra gli elenchi di preventivi (Preventivi e Lavori extra):
// selezione, tastiera, cestino, fondo delle righe, barra in vetro.

/// Quali righe sono selezionate, con le regole del Finder.
struct QuoteListSelection {
    private(set) var ids: Set<String> = []
    /// L'ultima riga toccata: da qui partono ⇧-clic e le frecce.
    private var anchor: String?

    mutating func click(_ id: String, in order: [String], flags: NSEvent.ModifierFlags) {
        if flags.contains(.command) {
            toggle(id)
        } else if flags.contains(.shift), let anchor,
                  let from = order.firstIndex(of: anchor), let to = order.firstIndex(of: id) {
            ids.formUnion(order[min(from, to)...max(from, to)])
        } else {
            select(id)
        }
    }

    /// Frecce: torna la riga d'arrivo, da portare sullo schermo.
    mutating func move(_ step: Int, in order: [String], extend: Bool) -> String? {
        guard !order.isEmpty else { return nil }
        let current = anchor.flatMap { order.firstIndex(of: $0) }
        let id = order[current.map { min(max($0 + step, 0), order.count - 1) } ?? (step > 0 ? 0 : order.count - 1)]
        if extend { ids.insert(id) } else { ids = [id] }
        anchor = id
        return id
    }

    mutating func toggle(_ id: String) {
        if ids.contains(id) { ids.remove(id) } else { ids.insert(id) }
        anchor = id
    }

    mutating func select(_ id: String) { ids = [id]; anchor = id }
    mutating func selectAll(_ order: [String]) { ids = Set(order) }
    mutating func clear() { ids = []; anchor = nil }
    /// Toglie le righe che non si vedono più (filtri, ricerca, cestino).
    mutating func keep(_ visible: Set<String>) { ids.formIntersection(visible) }
}

/// La tastiera di un elenco: frecce (con ⇧ si allarga), Invio, ⌘A, Esc, ⌫.
struct QuoteListKeyboard: ViewModifier {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Binding var list: QuoteListSelection
    let order: [String]
    let scroll: ScrollViewProxy
    /// Invio su una riga; di suo apre il preventivo.
    var open: ((String) -> Void)?
    let trash: (Set<String>) -> Void

    func body(content: Content) -> some View {
        content
            .onKeyPress(.upArrow, phases: .down) { move(-1, extend: $0.modifiers.contains(.shift)) }
            .onKeyPress(.downArrow, phases: .down) { move(1, extend: $0.modifiers.contains(.shift)) }
            .onKeyPress(.escape) {
                guard !list.ids.isEmpty else { return .ignored }
                withAnimation(Motion.resolve(Motion.glass, reduceMotion: reduceMotion)) { list.clear() }
                return .handled
            }
            .onKeyPress(.return) {
                guard list.ids.count == 1, let id = list.ids.first else { return .ignored }
                if let open { open(id) } else { model.openQuote(id) }
                return .handled
            }
            .onKeyPress(characters: ["a"]) { press in
                guard press.modifiers.contains(.command) else { return .ignored }
                withAnimation(Motion.resolve(Motion.glass, reduceMotion: reduceMotion)) { list.selectAll(order) }
                return .handled
            }
            // ⌫ arriva come tasto: `onDeleteCommand` da solo, qui, risponde solo al menu.
            .onKeyPress(keys: [.delete, .deleteForward, "\u{7F}"]) { _ in
                guard !list.ids.isEmpty else { return .ignored }
                trash(list.ids)
                return .handled
            }
            .onDeleteCommand {
                if !list.ids.isEmpty { trash(list.ids) }
            }
    }

    private func move(_ step: Int, extend: Bool) -> KeyPress.Result {
        guard !order.isEmpty else { return .ignored }
        withAnimation(Motion.resolve(Motion.snappy, reduceMotion: reduceMotion)) {
            if let id = list.move(step, in: order, extend: extend) { scroll.scrollTo(id) }
        }
        return .handled
    }
}

/// La conferma prima del cestino.
struct TrashQuotesAlert: ViewModifier {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Binding var request: Set<String>?

    func body(content: Content) -> some View {
        content.alert(title, isPresented: isPresented, presenting: request) { ids in
            Button("Sposta nel cestino", role: .destructive) {
                withAnimation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion)) { model.moveToTrash(ids) }
            }
            Button("Annulla", role: .cancel) {}
        } message: { ids in
            Text(message(ids))
        }
    }

    private var isPresented: Binding<Bool> {
        Binding(get: { request != nil }, set: { if !$0 { request = nil } })
    }

    private var title: String {
        guard let ids = request else { return "" }
        if ids.count == 1, let quote = model.quote(ids.first!) {
            return "Spostare «\(quote.title)» nel cestino?"
        }
        let extras = ids.filter { model.quote($0)?.isExtra == true }.count
        let what = extras == 0 ? "preventivi" : extras == ids.count ? "lavori extra" : "elementi"
        return "Spostare \(ids.count) \(what) nel cestino?"
    }

    private func message(_ ids: Set<String>) -> String {
        // Gli extra già selezionati non si contano due volte.
        let extras = model.quotes.filter { $0.parentID.map(ids.contains) == true && !ids.contains($0.id) }.count
        let withExtras = extras > 0 ? " Insieme \(extras == 1 ? "va" : "vanno") nel cestino anche \(Format.count(extras, "lavoro extra", "lavori extra"))." : ""
        return "Si possono recuperare dal Cestino per 30 giorni.\(withExtras)"
    }
}

/// Il fondo di una riga: al passaggio del puntatore un grigio leggero, da
/// selezionata un azzurro (grigio se la finestra non è in primo piano, come nel Finder).
struct RowShell<Content: View>: View {
    let isSelected: Bool
    @ViewBuilder let content: Content
    @State private var hovering = false
    @Environment(\.appearsActive) private var active

    var body: some View {
        content
            .background {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(fill)
            }
            .contentShape(.rect(cornerRadius: 10))
            .onHover { hovering = $0 }
            .animation(Motion.snappy, value: hovering)
            .animation(Motion.snappy, value: isSelected)
    }

    private var fill: Color {
        if isSelected { return active ? Color.accentColor.opacity(0.13) : Color.primary.opacity(0.07) }
        return Color.primary.opacity(hovering ? 0.04 : 0)
    }
}

// MARK: - Barra d'azione

/// La barra in vetro che sale dal basso quando si seleziona qualcosa. I
/// pulsanti sono pezzi di vetro nello stesso contenitore: «Apri» e «Duplica»
/// ci sono solo con un preventivo selezionato, e il vetro si allunga e si
/// accorcia invece di saltare.
struct SelectionBar: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let ids: Set<String>
    /// Nei lavori extra «Duplica» non c'è: la copia di un extra è un preventivo normale.
    var canDuplicate = true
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
                            if canDuplicate {
                                barButton("Duplica", "plus.square.on.square") {
                                    withAnimation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion)) { _ = model.duplicate(id) }
                                }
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
