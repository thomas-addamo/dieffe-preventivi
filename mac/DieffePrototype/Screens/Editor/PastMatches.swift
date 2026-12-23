import AppKit
import SwiftUI

/// «Dai preventivi passati»: le voci simili sotto la descrizione mentre si scrive, come
/// oggi. Sta in una finestrella sua: non viene mai tagliata dalla sezione e non
/// toglie il cursore al testo. Si sceglie con un clic, o con ↓ e poi Invio.
@Observable
@MainActor
final class PastMatches {
    fileprivate(set) var items: [PastItem] = []
    fileprivate(set) var highlighted: Int?
    @ObservationIgnored fileprivate var pick: (PastItem) -> Void = { _ in }
    @ObservationIgnored fileprivate var disable: () -> Void = {}
    @ObservationIgnored private var panel: NSPanel?
    @ObservationIgnored private var scrolling: NSObjectProtocol?

    static let rowHeight: CGFloat = 54
    static let headerHeight: CGFloat = 38

    var isOpen: Bool { panel?.isVisible == true }

    /// Chiamata a ogni modifica fatta scrivendo.
    func update(under view: NSTextView, items list: @autoclosure () -> [PastItem], pick: @escaping (PastItem) -> Void, disable: @escaping () -> Void) {
        guard WritingPrefs.shared.showsPriceMatches, view.string.count > 2 else { return close() }
        let found = list().similar(to: view.string, limit: 5)
        guard !found.isEmpty else { return close() }
        if found != items { highlighted = nil }
        items = found
        self.pick = pick
        self.disable = disable
        show(under: view)
    }

    func close() {
        guard let panel else { return }
        panel.parent?.removeChildWindow(panel)
        panel.orderOut(nil)
        highlighted = nil
        if let scrolling { NotificationCenter.default.removeObserver(scrolling) }
        scrolling = nil
    }

    /// ↓ e ↑: sopra la prima si torna al testo. `false` = il tasto è del testo.
    func move(_ step: Int) -> Bool {
        guard isOpen, step > 0 || highlighted != nil else { return false }
        let next = (highlighted ?? -1) + step
        highlighted = next < 0 ? nil : min(next, items.count - 1)
        return true
    }

    func pickHighlighted() -> Bool {
        guard isOpen, let highlighted, items.indices.contains(highlighted) else { return false }
        choose(items[highlighted])
        return true
    }

    fileprivate func choose(_ item: PastItem) {
        close()
        pick(item)
    }

    private func show(under view: NSTextView) {
        guard let window = view.window, let screen = window.screen else { return }
        let panel = self.panel ?? makePanel()
        self.panel = panel
        let field = window.convertToScreen(view.convert(view.bounds, to: nil))
        let size = NSSize(width: min(max(field.width + 20, 420), 680), height: Self.headerHeight + CGFloat(items.count) * Self.rowHeight + 8)
        // Sotto c'è la barretta dei formati: la tendina parte dopo. Se non ci sta, va sopra.
        var y = field.minY - 46 - size.height
        if y < screen.visibleFrame.minY + 8 { y = field.maxY + 12 }
        panel.setFrame(NSRect(x: field.minX - 10, y: y, width: size.width, height: size.height), display: true)
        guard !panel.isVisible else { return }
        window.addChildWindow(panel, ordered: .above)
        if let clip = view.enclosingScrollView?.contentView {
            scrolling = NotificationCenter.default.addObserver(forName: NSView.boundsDidChangeNotification, object: clip, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.close() }
            }
        }
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.animationBehavior = .utilityWindow
        panel.isReleasedWhenClosed = false
        let glass = NSGlassEffectView()
        glass.cornerRadius = 18
        glass.contentView = FirstClickView(rootView: PastMatchesList(matches: self))
        panel.contentView = glass
        return panel
    }
}

/// Il primo clic sceglie subito, anche se la finestrella non è attiva.
private final class FirstClickView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

private struct PastMatchesList: View {
    let matches: PastMatches

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Dai preventivi passati").font(.df(.footnote).weight(.semibold)).foregroundStyle(.secondary)
                Spacer()
                Button("Non mostrare più") { matches.disable() }
                    .buttonStyle(.link)
                    .font(.df(.footnote))
                    .help("Si riattiva da Impostazioni, Assistenza alla scrittura")
            }
            .padding(.horizontal, 20)
            .frame(height: PastMatches.headerHeight)
            ForEach(Array(matches.items.enumerated()), id: \.element.id) { index, item in
                PopoverRow(isHighlighted: index == matches.highlighted) { matches.choose(item) } onHover: { matches.highlighted = index } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.text)
                        Text(item.origin).font(.df(.caption)).opacity(0.75)
                    }
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Text("\(Format.currency(item.price)) / \(item.unit)").monospacedDigit().fixedSize()
                }
                .frame(height: PastMatches.rowHeight)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Voci simili dai preventivi passati")
    }
}
