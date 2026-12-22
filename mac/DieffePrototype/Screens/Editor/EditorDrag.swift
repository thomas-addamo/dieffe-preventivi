import AppKit
import SwiftUI

/// Spostare voci e sezioni col trascinamento.
///
/// La voce presa si solleva e segue il puntatore; le altre le fanno posto
/// scivolando, anche da una sezione all'altra. Finché non si lascia, la pagina
/// non viene ricalcolata: gli elementi si spostano e basta, per questo è fluido.
/// Le sezioni sono alte: si solleva la testata e una linea dice dove andrà.
@Observable
@MainActor
final class EditorDrag {
    enum Kind { case item, section }

    struct Lifted: Equatable {
        let kind: Kind
        let id: String
        /// Dov'era quando è stata presa, nelle coordinate della pagina.
        let frame: CGRect
    }

    /// Un punto in cui si può lasciare.
    private struct Slot {
        let y: CGFloat
        let sectionID: String
        let before: String?
    }

    static let space = "editor.page"

    /// Da quando si comincia a trascinare: le righe misurano dove sono.
    private(set) var isActive = false { didSet { HoverGate.shared.isDragging = isActive } }
    private(set) var lifted: Lifted?
    /// Dove si apre il posto; `nil` = torna dov'era. Cambia solo quando si passa una riga.
    private(set) var insertion: CGFloat?
    /// Il bordo superiore di ciò che è sollevato: cambia a ogni movimento, lo legge solo lui.
    private(set) var y: CGFloat = 0

    @ObservationIgnored fileprivate var frames: [String: CGRect] = [:]
    @ObservationIgnored fileprivate weak var anchor: NSView?
    @ObservationIgnored private var slots: [Slot] = []
    @ObservationIgnored private var slot: Slot?
    @ObservationIgnored private var grab: CGFloat = 0
    @ObservationIgnored private var pointer: CGFloat = 0
    @ObservationIgnored private var isSettling = false
    @ObservationIgnored private var scrolling: Task<Void, Never>?
    @ObservationIgnored private var escape: Any?
    /// Dopo Esc il gesto continua finché non si lascia il pulsante: va ignorato.
    @ObservationIgnored private var isCancelled = false

    // MARK: Il gesto

    func move(_ kind: Kind, _ id: String, start: CGFloat, to location: CGFloat, model: QuoteEditorModel, collapsed: Set<String>) {
        guard !isSettling, !isCancelled else { return }
        pointer = location
        guard isActive else {
            frames = [:]
            isActive = true
            return
        }
        if lifted == nil {
            // Le misure arrivano al fotogramma dopo l'inizio.
            guard let frame = frames[(kind == .item ? "row:" : "card:") + id] else { return }
            grab = start - frame.minY
            slots = kind == .item ? itemSlots(model, collapsed) : sectionSlots(id, model)
            y = frame.minY
            lifted = Lifted(kind: kind, id: id, frame: frame)
            watchEscape()
            startScrolling()
        }
        follow()
    }

    func drop(model: QuoteEditorModel) {
        defer { isCancelled = false }
        guard !isSettling, let lifted else { return isCancelled ? () : reset() }
        stopWatching()
        isSettling = true
        let slot = insertion == nil ? nil : slot
        let landing: CGFloat = switch lifted.kind {
        case .item: insertion.map { $0 > lifted.frame.minY ? $0 - lifted.frame.height : $0 } ?? lifted.frame.minY
        case .section: y
        }
        withAnimation(.snappy(duration: 0.2), completionCriteria: .logicallyComplete) {
            y = landing
        } completion: {
            // Le righe sono già al loro posto: lo scambio vero non si deve vedere.
            var transaction = Transaction()
            transaction.disablesAnimations = lifted.kind == .item
            transaction.animation = lifted.kind == .item ? nil : Motion.smooth
            withTransaction(transaction) {
                if let slot {
                    switch lifted.kind {
                    case .item: model.moveItems([lifted.id], toSection: slot.sectionID, before: slot.before)
                    case .section: model.moveSections([lifted.id], before: slot.before)
                    }
                }
                self.reset()
            }
        }
    }

    private func cancel() {
        guard lifted != nil, !isSettling else { return }
        isCancelled = true
        stopWatching()
        withAnimation(.snappy(duration: 0.2), completionCriteria: .logicallyComplete) {
            insertion = nil
            y = lifted?.frame.minY ?? 0
        } completion: { self.reset() }
    }

    private func reset() {
        stopWatching()
        isActive = false
        lifted = nil
        insertion = nil
        slot = nil
        slots = []
        isSettling = false
    }

    // MARK: Dove va

    private func itemSlots(_ model: QuoteEditorModel, _ collapsed: Set<String>) -> [Slot] {
        model.quote.sections.filter { !collapsed.contains($0.id) }.flatMap { section -> [Slot] in
            let rows = section.items.compactMap { item in
                frames["row:\(item.id)"].map { Slot(y: $0.minY, sectionID: section.id, before: item.id) }
            }
            let end = section.items.last.flatMap { frames["row:\($0.id)"]?.maxY } ?? frames["foot:\(section.id)"]?.minY
            return rows + (end.map { [Slot(y: $0, sectionID: section.id, before: nil)] } ?? [])
        }
    }

    /// Le opzionali restano tra loro, in fondo.
    private func sectionSlots(_ id: String, _ model: QuoteEditorModel) -> [Slot] {
        let sections = model.quote.sections
        guard let moved = sections.first(where: { $0.id == id }) else { return [] }
        let group = sections.filter { $0.isOptional == moved.isOptional }
        let next = sections.first { $0.isOptional && !moved.isOptional }?.id
        return group.compactMap { section in
            frames["card:\(section.id)"].map { Slot(y: $0.minY - 8, sectionID: section.id, before: section.id) }
        } + (group.last.flatMap { frames["card:\($0.id)"] }.map { [Slot(y: $0.maxY + 8, sectionID: id, before: next)] } ?? [])
    }

    private func follow() {
        guard let lifted, let first = slots.first, let last = slots.last else { return }
        let height = lifted.kind == .item ? lifted.frame.height : 46
        y = min(max(pointer - (lifted.kind == .item ? grab : min(grab, height)), first.y - 30), last.y + 30)

        // Il posto più vicino al bordo che va avanti: si apre a metà della riga accanto.
        let up = y < lifted.frame.minY
        let edge = lifted.kind == .section ? pointer : up ? y : y + height
        let inside = (lifted.frame.minY - 9)...(lifted.frame.maxY + 9)
        let candidates = lifted.kind == .section ? slots
            : slots.filter { up ? $0.y <= lifted.frame.minY + 0.5 : $0.y >= lifted.frame.maxY - 0.5 }
        guard let nearest = candidates.min(by: { abs($0.y - edge) < abs($1.y - edge) }) else { return }
        slot = nearest
        let stays = lifted.kind == .item
            ? abs(nearest.y - (up ? lifted.frame.minY : lifted.frame.maxY)) < 0.6 && owner(nearest) == lifted.id
            : inside.contains(nearest.y)
        let new: CGFloat? = stays ? nil : nearest.y
        guard new != insertion else { return }
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        withAnimation(Motion.resolve(.snappy(duration: 0.22), reduceMotion: reduceMotion)) { insertion = new }
    }

    /// Il posto prima di sé stessa, o subito dopo: la voce non si muove.
    private func owner(_ slot: Slot) -> String? {
        guard let lifted, let own = slots.firstIndex(where: { $0.before == lifted.id }) else { return nil }
        let isOwn = slot.sectionID == slots[own].sectionID
        return isOwn ? lifted.id : nil
    }

    /// Di quanto si sposta ciò che stava all'altezza `y` per fare posto.
    fileprivate func shift(at y: CGFloat) -> CGFloat {
        guard let lifted, lifted.kind == .item, let insertion else { return 0 }
        if insertion >= lifted.frame.maxY - 0.5 { return y > lifted.frame.maxY - 0.5 && y < insertion - 0.5 ? -lifted.frame.height : 0 }
        return y > insertion + 0.5 && y < lifted.frame.minY + 0.5 ? lifted.frame.height : 0
    }

    // MARK: Scorrimento ai bordi ed Esc

    private func startScrolling() {
        scrolling = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(8))
                guard !Task.isCancelled, let self else { return }
                scrollNearEdge()
            }
        }
    }

    private func scrollNearEdge() {
        guard let anchor, let scroll = anchor.enclosingScrollView, let document = scroll.documentView else { return }
        let clip = scroll.contentView
        let inClip = anchor.convert(CGPoint(x: 0, y: pointer), to: clip).y - clip.bounds.minY
        let top = inClip - clip.contentInsets.top - 50, bottom = clip.bounds.height - 50 - inClip
        let speed: CGFloat = top < 0 ? max(top, -50) / 6 : bottom < 0 ? min(-bottom, 50) / 6 : 0
        guard speed != 0 else { return }
        let old = clip.bounds.minY
        let limit = max(document.frame.height + clip.contentInsets.bottom - clip.bounds.height, -clip.contentInsets.top)
        let new = min(max(old + speed, -clip.contentInsets.top), limit)
        guard new != old else { return }
        clip.scroll(to: CGPoint(x: clip.bounds.minX, y: new))
        scroll.reflectScrolledClipView(clip)
        pointer += new - old
        follow()
    }

    private func watchEscape() {
        escape = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard event.keyCode == 53 else { return event }
            MainActor.assumeIsolated { self?.cancel() }
            return nil
        }
    }

    private func stopWatching() {
        scrolling?.cancel()
        if let escape { NSEvent.removeMonitor(escape) }
        escape = nil
    }
}

// MARK: - Chi si sposta

extension View {
    /// Una riga, una testata o un fondo di sezione che fa posto a ciò che si trascina.
    func makesRoom(_ id: String, _ drag: EditorDrag) -> some View { modifier(MakesRoom(id: id, drag: drag)) }

    /// Il riquadro di una sezione: i bordi seguono le righe che entrano ed escono.
    func sectionCard(_ id: String, _ drag: EditorDrag) -> some View { modifier(SectionCardShape(id: id, drag: drag)) }

    /// Da qui si prende e si trascina.
    func dragHandle(_ kind: EditorDrag.Kind, _ id: String, model: QuoteEditorModel, ui: EditorUI) -> some View {
        gesture(DragGesture(minimumDistance: 3, coordinateSpace: .named(EditorDrag.space))
            .onChanged { ui.drag.move(kind, id, start: $0.startLocation.y, to: $0.location.y, model: model, collapsed: ui.collapsedSections) }
            .onEnded { _ in ui.drag.drop(model: model) })
    }
}

/// Misura solo quando serve, una volta per trascinamento.
private struct FrameReader: View {
    let id: String
    let drag: EditorDrag

    var body: some View {
        if drag.isActive {
            Color.clear.onGeometryChange(for: CGRect.self) { $0.frame(in: .named(EditorDrag.space)) } action: { frame in
                if drag.lifted == nil { drag.frames[id] = frame }
            }
        }
    }
}

private struct MakesRoom: ViewModifier {
    let id: String
    let drag: EditorDrag

    private var isLifted: Bool { drag.lifted.map { $0.kind == .item && "row:\($0.id)" == id } ?? false }

    func body(content: Content) -> some View {
        content
            .opacity(isLifted ? 0 : 1)
            .offset(y: isLifted || drag.lifted == nil ? 0 : drag.frames[id].map { drag.shift(at: $0.midY) } ?? 0)
            .background { FrameReader(id: id, drag: drag) }
    }
}

private struct SectionCardShape: ViewModifier {
    let id: String
    let drag: EditorDrag

    func body(content: Content) -> some View {
        let frame = drag.lifted == nil ? nil : drag.frames["card:\(id)"]
        let shape = CardOutline(top: frame.map { drag.shift(at: $0.minY) } ?? 0, bottom: frame.map { drag.shift(at: $0.maxY) } ?? 0)
        content
            .background(shape.fill(Theme.cardFill))
            .clipShape(CardBounds(top: shape.top, bottom: shape.bottom))
            .overlay { shape.stroke(Theme.hairline, lineWidth: 0.5).allowsHitTesting(false) }
            .opacity(drag.lifted.map { $0.kind == .section && $0.id == id } ?? false ? 0.4 : 1)
            .background { FrameReader(id: "card:\(id)", drag: drag) }
    }
}

private struct CardOutline: Shape {
    var top: CGFloat
    var bottom: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { .init(top, bottom) }
        set { (top, bottom) = (newValue.first, newValue.second) }
    }

    func path(in rect: CGRect) -> Path {
        Path(roundedRect: CGRect(x: rect.minX, y: rect.minY + top, width: rect.width, height: max(rect.height + bottom - top, 0)),
             cornerRadius: Theme.cardRadius, style: .continuous)
    }
}

/// Lo stesso riquadro senza angoli: ritagliare un rettangolo non costa nulla.
private struct CardBounds: Shape {
    var top: CGFloat
    var bottom: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { .init(top, bottom) }
        set { (top, bottom) = (newValue.first, newValue.second) }
    }

    func path(in rect: CGRect) -> Path {
        Path(CGRect(x: rect.minX, y: rect.minY + top, width: rect.width, height: max(rect.height + bottom - top, 0)))
    }
}

// MARK: - Ciò che è sollevato

/// Sopra la pagina: il posto che si apre e la voce (o la testata) che segue il puntatore.
struct DragLayer: View {
    let model: QuoteEditorModel
    let ui: EditorUI
    let metrics: EditorMetrics
    let focus: EditorFocus

    var body: some View {
        if let lifted = ui.drag.lifted {
            ZStack(alignment: .topLeading) {
                Color.clear
                switch lifted.kind {
                case .item:
                    RoundedRectangle(cornerRadius: 9)
                        .fill(Color.accentColor.opacity(0.10))
                        .strokeBorder(Color.accentColor.opacity(0.35), lineWidth: 1)
                        .frame(width: lifted.frame.width - 12, height: lifted.frame.height - 6)
                        .offset(x: lifted.frame.minX + 6, y: slotY(lifted) + 3)
                    if let (section, item) = model.locate(lifted.id) {
                        Floating(drag: ui.drag, lifted: lifted) {
                            EditorItemRow(item: item, number: section.number(of: item), sectionID: section.id,
                                          countsInTotal: !section.lumpSum, isReadOnly: true, focused: nil,
                                          model: model, ui: ui, focus: focus, metrics: metrics, isFloating: true)
                        }
                    }
                case .section:
                    if let section = model.section(lifted.id) {
                        Floating(drag: ui.drag, lifted: lifted) { SectionPreview(section: section) }
                    }
                    if let insertion = ui.drag.insertion {
                        Capsule().fill(Color.accentColor)
                            .frame(width: lifted.frame.width, height: 3)
                            .offset(x: lifted.frame.minX, y: insertion - 1.5)
                    }
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .transition(.identity)
        }
    }

    private func slotY(_ lifted: EditorDrag.Lifted) -> CGFloat {
        guard let insertion = ui.drag.insertion else { return lifted.frame.minY }
        return insertion > lifted.frame.minY ? insertion - lifted.frame.height : insertion
    }
}

private struct Floating<Content: View>: View {
    let drag: EditorDrag
    let lifted: EditorDrag.Lifted
    @ViewBuilder let content: Content
    @State private var isUp = false

    var body: some View {
        content
            .frame(width: lifted.frame.width, height: lifted.kind == .item ? lifted.frame.height : 46)
            .background(Theme.cardFill, in: .rect(cornerRadius: 11))
            .overlay(RoundedRectangle(cornerRadius: 11).strokeBorder(.primary.opacity(0.12), lineWidth: 0.5))
            .compositingGroup()
            .shadow(color: .black.opacity(isUp ? 0.22 : 0), radius: isUp ? 14 : 0, y: isUp ? 6 : 0)
            .scaleEffect(isUp ? 1.012 : 1)
            .offset(x: lifted.frame.minX, y: drag.y)
            .onAppear { withAnimation(.snappy(duration: 0.18)) { isUp = true } }
    }
}

private struct SectionPreview: View {
    let section: EditorSection
    private var tint: Color { section.isOptional ? .purple : .accentColor }

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "line.3.horizontal").font(.system(size: 11, weight: .medium)).foregroundStyle(.tertiary)
            Text(section.code).font(.system(size: 15, weight: .bold, design: .monospaced)).foregroundStyle(tint)
            Text(section.title.isEmpty ? "Senza titolo" : section.title).font(.df(.headline)).lineLimit(1)
            Text(Format.count(section.items.count, "voce", "voci")).font(.df(.footnote)).foregroundStyle(.secondary)
            Spacer(minLength: 8)
            Text(Format.currency(section.total)).font(.df(.headline)).monospacedDigit()
        }
        .padding(.horizontal, 14)
        .frame(maxHeight: .infinity)
        .background(tint.opacity(0.075), in: .rect(cornerRadius: 11))
    }
}

/// Un punto fermo nella pagina, per sapere quanto si è scorso.
struct DragAnchor: NSViewRepresentable {
    let drag: EditorDrag

    func makeNSView(context: Context) -> NSView { Flipped() }
    func updateNSView(_ view: NSView, context: Context) { drag.anchor = view }

    private final class Flipped: NSView {
        override var isFlipped: Bool { true }
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
    }
}
