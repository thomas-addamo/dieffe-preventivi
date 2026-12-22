import AppKit
import SwiftUI

/// Formattazione del punto in cui si scrive: la leggono la barra sopra il foglio e il menu Formato.
@Observable
@MainActor
final class LetterFormatter {
    fileprivate(set) var style = LetterDoc.Style()
    fileprivate(set) var paragraph = LetterDoc.Paragraph()
    fileprivate(set) var canUndo = false
    fileprivate(set) var canRedo = false
    fileprivate(set) var isActive = false
    @ObservationIgnored fileprivate weak var view: LetterTextView?

    var size: Double { style.size ?? paragraph.kind.size }

    func setStyle(_ change: (inout LetterDoc.Style) -> Void) { view?.change(style: change); view?.takeFocus() }
    func setParagraph(_ change: (inout LetterDoc.Paragraph) -> Void) { view?.change(paragraph: change); view?.takeFocus() }

    func toggle(_ mark: WritableKeyPath<LetterDoc.Style, Bool>) {
        let isOn = style[keyPath: mark]
        setStyle { $0[keyPath: mark] = !isOn }
    }

    /// Sceglierlo di nuovo riporta al testo normale.
    func toggle(_ kind: LetterDoc.Kind) {
        let isOn = paragraph.kind == kind
        setParagraph { $0.kind = isOn ? .text : kind; if !kind.isList || isOn { $0.level = 0 } }
    }

    func setKind(_ kind: LetterDoc.Kind) {
        setParagraph { $0.kind = kind; $0.level = 0 }
        // Un titolo ha la sua misura: quella scelta a mano non vale più.
        setStyle { $0.size = nil }
    }

    func step(_ direction: Int) {
        let sizes = LetterDoc.sizes, now = size
        guard let next = direction > 0 ? sizes.first(where: { $0 > now }) : sizes.last(where: { $0 < now }) else { return }
        setStyle { $0.size = next }
    }

    func addDivider() { view?.addDivider(); view?.takeFocus() }

    func clear() {
        setStyle { $0 = .init() }
        setParagraph { $0 = .init() }
    }

    func undo() { view?.history.undo() }
    func redo() { view?.history.redo() }
    func focus() { view?.takeFocus() }
}

struct LetterField: NSViewRepresentable {
    static let minHeight: CGFloat = 480
    @Binding var doc: LetterDoc
    let formatter: LetterFormatter

    final class Coordinator {
        /// La vista non tiene in vita il suo testo: lo fa chi la crea.
        let storage = NSTextStorage()
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> LetterTextView {
        let layout = LetterLayoutManager()
        layout.scale = LetterText.screen
        let container = NSTextContainer(size: NSSize(width: 600, height: CGFloat.greatestFiniteMagnitude))
        container.widthTracksTextView = true
        container.lineFragmentPadding = 0
        layout.addTextContainer(container)
        context.coordinator.storage.addLayoutManager(layout)
        let view = LetterTextView(frame: NSRect(x: 0, y: 0, width: 600, height: Self.minHeight), textContainer: container)
        view.configure()
        view.load(doc)
        return view
    }

    func updateNSView(_ view: LetterTextView, context: Context) {
        view.onChange = { doc = $0 }
        view.formatter = formatter
        formatter.view = view
        // Cambiata da fuori (Nuova, archivio, copia), non da chi scrive.
        if view.source != doc { view.load(doc) }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: LetterTextView, context: Context) -> CGSize? {
        guard let width = proposal.width, width.isFinite, width > 0 else { return nil }
        return CGSize(width: width, height: max(Self.minHeight, nsView.height(forWidth: width)))
    }
}

/// Il foglio in cui si scrive. Annulla e Ripristina sono quelli di sistema: ogni
/// cambio, anche di sola formattazione, passa da `edit`.
final class LetterTextView: NSTextView, NSTextViewDelegate {
    fileprivate var onChange: (LetterDoc) -> Void = { _ in }
    fileprivate weak var formatter: LetterFormatter?
    fileprivate private(set) var source = LetterDoc()
    fileprivate let history = UndoManager()
    private var isLoading = false
    /// Il paragrafo toccato, com'era prima della modifica in corso.
    private var before: (paragraph: LetterDoc.Paragraph, hadTrailing: Bool) = (.init(), true)
    private var measured: (width: CGFloat, height: CGFloat)?

    private static let clipboard = NSPasteboard.PasteboardType("it.dieffe.lettera")
    private var scale: CGFloat { LetterText.screen }
    private var letterLayout: LetterLayoutManager? { layoutManager as? LetterLayoutManager }
    private var trailing: LetterDoc.Paragraph {
        get { letterLayout?.trailing ?? .init() }
        set { letterLayout?.trailing = newValue }
    }
    private var text: NSString { string as NSString }
    private var hasTrailing: Bool { text.length == 0 || text.character(at: text.length - 1) == 10 }

    fileprivate func configure() {
        delegate = self
        appearance = NSAppearance(named: .aqua) // il foglio è bianco anche al buio
        drawsBackground = false
        insertionPointColor = .controlAccentColor
        isRichText = true
        importsGraphics = false
        usesFontPanel = false
        usesRuler = false
        allowsUndo = true
        isAutomaticTextReplacementEnabled = true
        isContinuousSpellCheckingEnabled = true
        textContainerInset = .zero
        isVerticallyResizable = true
        isHorizontallyResizable = false
        autoresizingMask = [.width]
        setAccessibilityLabel("Testo della comunicazione")
    }

    fileprivate func load(_ doc: LetterDoc) {
        isLoading = true
        source = doc
        trailing = doc.blocks.last?.paragraph ?? .init()
        textStorage?.setAttributedString(LetterText.attributed(doc.blocks, scale: scale))
        setSelectedRange(NSRange(location: 0, length: 0))
        history.removeAllActions()
        isLoading = false
        measured = nil
        if text.length == 0 { typingAttributes = LetterText.attributes(.init(), trailing, scale: scale) }
        invalidateIntrinsicContentSize()
        refresh()
    }

    fileprivate func takeFocus() { if window?.firstResponder !== self { window?.makeFirstResponder(self) } }

    fileprivate func height(forWidth width: CGFloat) -> CGFloat {
        if let measured, abs(measured.width - width) < 0.5 { return measured.height }
        guard let layoutManager, let textContainer else { return 0 }
        if abs(frame.width - width) >= 0.5 { setFrameSize(NSSize(width: width, height: frame.height)) }
        layoutManager.ensureLayout(for: textContainer)
        let height = ceil(max(layoutManager.usedRect(for: textContainer).maxY, layoutManager.extraLineFragmentRect.maxY)) + 8
        measured = (width, height)
        return height
    }

    // MARK: Formattazione

    /// Un cambio che si può annullare. `string` nil = cambia solo l'aspetto.
    private func edit(_ range: NSRange, _ replacement: NSAttributedString? = nil, _ change: (NSTextStorage) -> Void) {
        guard let textStorage, shouldChangeText(in: range, replacementString: replacement?.string) else { return }
        textStorage.beginEditing()
        change(textStorage)
        textStorage.endEditing()
        didChangeText()
    }

    private func style(at attributes: [NSAttributedString.Key: Any]) -> LetterDoc.Style { attributes[.letterStyle] as? LetterDoc.Style ?? .init() }

    private func paragraphRange(at location: Int) -> NSRange { text.paragraphRange(for: NSRange(location: min(location, text.length), length: 0)) }

    private func paragraph(at location: Int) -> LetterDoc.Paragraph {
        let range = paragraphRange(at: location)
        return range.length == 0 ? trailing : LetterText.paragraph(attributedString(), at: range.location)
    }

    fileprivate func change(style change: (inout LetterDoc.Style) -> Void) {
        let range = selectedRange()
        var typing = style(at: typingAttributes)
        change(&typing)
        if range.length == 0 {
            typingAttributes = LetterText.attributes(typing, paragraph(at: range.location), scale: scale)
        } else {
            edit(range) { storage in
                storage.enumerateAttributes(in: range) { attributes, piece, _ in
                    guard attributes[.attachment] == nil else { return }
                    var style = style(at: attributes)
                    change(&style)
                    storage.setAttributes(LetterText.attributes(style, attributes[.letterParagraph] as? LetterDoc.Paragraph ?? .init(), scale: scale), range: piece)
                }
            }
        }
        refresh()
    }

    fileprivate func change(paragraph change: (inout LetterDoc.Paragraph) -> Void) {
        let selection = selectedRange()
        let range = text.paragraphRange(for: selection)
        if range.length > 0 {
            edit(range) { storage in
                var start = range.location
                while start < range.upperBound {
                    let piece = text.paragraphRange(for: NSRange(location: start, length: 0))
                    var paragraph = LetterText.paragraph(storage, at: piece.location)
                    if paragraph.kind != .divider {
                        change(&paragraph)
                        set(paragraph, in: piece, storage)
                    }
                    start = piece.upperBound
                }
            }
        }
        // L'ultima riga, se è vuota e selezionata.
        if hasTrailing, selection.upperBound == text.length {
            var paragraph = trailing
            change(&paragraph)
            trailing = paragraph
            emit()
            needsDisplay = true
        }
        typingAttributes = LetterText.attributes(style(at: typingAttributes), self.paragraph(at: selection.location), scale: scale)
        layoutChanged()
        refresh()
    }

    private func set(_ paragraph: LetterDoc.Paragraph, in range: NSRange, _ storage: NSTextStorage) {
        storage.enumerateAttributes(in: range) { attributes, piece, _ in
            var fresh = LetterText.attributes(style(at: attributes), paragraph, scale: scale)
            if let attachment = attributes[.attachment] { fresh[.attachment] = attachment }
            storage.setAttributes(fresh, range: piece)
        }
    }

    fileprivate func addDivider() {
        let row = paragraphRange(at: selectedRange().upperBound)
        let kind = paragraph(at: row.location)
        let next = LetterText.attributes(.init(), .init(), scale: scale)
        let line = NSMutableAttributedString()
        let isBlank = text.substring(with: row).trimmingCharacters(in: .newlines).isEmpty
        let endsWithBreak = row.length > 0 && text.character(at: row.upperBound - 1) == 10
        // Su una riga vuota la linea ne prende il posto, se no va sotto.
        let place = isBlank ? NSRange(location: row.location, length: 0) : NSRange(location: endsWithBreak ? row.upperBound - 1 : row.upperBound, length: 0)
        if !isBlank { line.append(NSAttributedString(string: "\n", attributes: LetterText.attributes(.init(), kind, scale: scale))) }
        line.append(LetterText.divider(scale: scale))
        if isBlank || !endsWithBreak { line.append(NSAttributedString(string: "\n", attributes: next)) }
        edit(place, line) { $0.replaceCharacters(in: place, with: line) }
        if hasTrailing { trailing = .init() }
        setSelectedRange(NSRange(location: min(place.location + line.length + (isBlank || !endsWithBreak ? 0 : 1), text.length), length: 0))
        typingAttributes = LetterText.attributes(.init(), paragraph(at: selectedRange().location), scale: scale)
        emit()
        refresh()
    }

    // MARK: Dopo ogni modifica

    override func shouldChangeText(in range: NSRange, replacementString: String?) -> Bool {
        if !isLoading { before = (paragraph(at: range.location), hasTrailing) }
        return super.shouldChangeText(in: range, replacementString: replacementString)
    }

    func textDidChange(_ notification: Notification) {
        guard !isLoading, !hasMarkedText() else { return }
        // Tolto l'ultimo testo di una riga d'elenco, la riga resta un elenco.
        if hasTrailing, !before.hadTrailing { trailing = before.paragraph.kind == .divider ? .init() : before.paragraph }
        if !history.isUndoing, !history.isRedoing { tidy() }
        emit()
        layoutChanged()
        refresh()
    }

    /// Unendo due paragrafi, tutto prende il tipo del primo.
    private func tidy() {
        let range = paragraphRange(at: selectedRange().location)
        guard range.length > 0 else { return }
        let storage = attributedString()
        let paragraph = LetterText.paragraph(storage, at: range.location)
        var isMixed = false
        storage.enumerateAttribute(.letterParagraph, in: range) { value, _, _ in if value as? LetterDoc.Paragraph != paragraph { isMixed = true } }
        guard isMixed else { return }
        edit(range) { set(paragraph, in: range, $0) }
    }

    private func layoutChanged() {
        measured = nil
        invalidateIntrinsicContentSize()
        // Quando il foglio si è allungato, il cursore deve restare in vista.
        Task { if window?.firstResponder === self { scrollRangeToVisible(selectedRange()) } }
    }

    private func emit() {
        let doc = LetterDoc(blocks: LetterText.blocks(attributedString(), trailing: trailing))
        guard doc != source else { return }
        source = doc
        onChange(doc)
    }

    func textViewDidChangeSelection(_ notification: Notification) {
        guard !isLoading else { return }
        let range = selectedRange()
        if range.length == 0, hasTrailing, range.location == text.length {
            typingAttributes = LetterText.attributes(style(at: typingAttributes), trailing, scale: scale)
        }
        refresh()
    }

    private func refresh() {
        guard let formatter else { return }
        let range = selectedRange()
        var style = style(at: typingAttributes)
        if range.length > 0 {
            var first = true
            attributedString().enumerateAttributes(in: range) { attributes, piece, _ in
                // Gli «a capo» da soli non contano.
                guard !text.substring(with: piece).trimmingCharacters(in: .newlines).isEmpty else { return }
                let next = self.style(at: attributes)
                if first { style = next; first = false; return }
                style.bold = style.bold && next.bold
                style.italic = style.italic && next.italic
                style.underline = style.underline && next.underline
                style.strike = style.strike && next.strike
            }
        }
        let paragraph = paragraph(at: range.location)
        if formatter.style != style { formatter.style = style }
        if formatter.paragraph != paragraph { formatter.paragraph = paragraph }
        if formatter.canUndo != history.canUndo { formatter.canUndo = history.canUndo }
        if formatter.canRedo != history.canRedo { formatter.canRedo = history.canRedo }
    }

    func undoManager(for view: NSTextView) -> UndoManager? { history }

    override func becomeFirstResponder() -> Bool {
        guard super.becomeFirstResponder() else { return false }
        formatter?.isActive = true
        return true
    }

    override func resignFirstResponder() -> Bool {
        guard super.resignFirstResponder() else { return false }
        formatter?.isActive = false
        return true
    }

    // MARK: Tasti

    /// Il cursore non si ferma accanto a una linea di divisione: la scavalca.
    func textView(_ textView: NSTextView, willChangeSelectionFromCharacterRange old: NSRange, toCharacterRange new: NSRange) -> NSRange {
        guard !isLoading, new.length == 0, new.location < text.length, paragraph(at: new.location).kind == .divider else { return new }
        let row = paragraphRange(at: new.location)
        let back = new.location < old.location && row.location > 0
        return NSRange(location: back ? row.location - 1 : row.upperBound, length: 0)
    }

    override func insertText(_ string: Any, replacementRange: NSRange) {
        // «- », «1. », «> », «# » a inizio riga, come sul sito.
        let range = selectedRange()
        if string as? String == " ", range.length == 0, paragraph(at: range.location).kind == .text {
            let row = paragraphRange(at: range.location)
            let kinds: [String: LetterDoc.Kind] = ["-": .bullet, "*": .bullet, "1.": .ordered, ">": .quote, "#": .title, "##": .subtitle, "###": .heading]
            let typed = NSRange(row.location..<range.location)
            if let kind = kinds[text.substring(with: typed)] {
                edit(typed, NSAttributedString()) { $0.deleteCharacters(in: typed) }
                reshape { $0.kind = kind }
                return
            }
        }
        super.insertText(string, replacementRange: replacementRange)
    }

    private func reshape(_ change: (inout LetterDoc.Paragraph) -> Void) { self.change(paragraph: change) }

    override func doCommand(by selector: Selector) {
        let range = selectedRange()
        let row = paragraphRange(at: range.location)
        let paragraph = paragraph(at: range.location)
        let isBlank = text.substring(with: row).trimmingCharacters(in: .newlines).isEmpty
        switch selector {
        case #selector(insertNewline(_:)) where NSApp.currentEvent?.modifierFlags.contains(.shift) == true:
            super.doCommand(by: #selector(insertLineBreak(_:)))
        case #selector(insertNewline(_:)) where range.length == 0 && isBlank && (paragraph.kind.isList || paragraph.kind == .quote):
            // Invio su una riga vuota esce dall'elenco, un rientro alla volta.
            reshape { if $0.level > 0 { $0.level -= 1 } else { $0.kind = .text } }
        case #selector(insertNewline(_:)) where paragraph.kind.isHeading:
            super.doCommand(by: selector)
            // Sotto un titolo si torna a scrivere testo normale.
            let next = paragraphRange(at: selectedRange().location)
            guard text.substring(with: next).trimmingCharacters(in: .newlines).isEmpty else { return }
            reshape { $0.kind = .text }
            change(style: { $0.size = nil })
        case #selector(deleteBackward(_:)) where range.length == 0 && range.location == row.location:
            if paragraph.kind != .text {
                reshape { if $0.level > 0 { $0.level -= 1 } else { $0.kind = .text } }
            } else if row.location > 0, self.paragraph(at: row.location - 1).kind == .divider {
                let line = paragraphRange(at: row.location - 1)
                edit(line, NSAttributedString()) { $0.deleteCharacters(in: line) }
            } else {
                super.doCommand(by: selector)
            }
        case #selector(insertTab(_:)):
            if paragraph.kind.isList { reshape { $0.level = min($0.level + 1, 3) } } else { window?.selectNextKeyView(self) }
        case #selector(insertBacktab(_:)):
            if paragraph.kind.isList, paragraph.level > 0 { reshape { $0.level -= 1 } } else { window?.selectPreviousKeyView(self) }
        case #selector(cancelOperation(_:)): window?.makeFirstResponder(nil)
        default: super.doCommand(by: selector)
        }
    }

    // MARK: Copia e incolla

    override var writablePasteboardTypes: [NSPasteboard.PasteboardType] { [Self.clipboard] + super.writablePasteboardTypes }
    override var readablePasteboardTypes: [NSPasteboard.PasteboardType] { [Self.clipboard, .rtf, .string] }

    override func writeSelection(to pasteboard: NSPasteboard, type: NSPasteboard.PasteboardType) -> Bool {
        guard type == Self.clipboard else { return super.writeSelection(to: pasteboard, type: type) }
        let piece = attributedString().attributedSubstring(from: selectedRange())
        guard let data = try? JSONEncoder().encode(LetterText.blocks(piece, trailing: .init())) else { return false }
        return pasteboard.setData(data, forType: type)
    }

    override func readSelection(from pasteboard: NSPasteboard, type: NSPasteboard.PasteboardType) -> Bool {
        let blocks: [LetterDoc.Block]?
        switch type {
        case Self.clipboard: blocks = pasteboard.data(forType: type).flatMap { try? JSONDecoder().decode([LetterDoc.Block].self, from: $0) }
        case .rtf: blocks = pasteboard.data(forType: .rtf).flatMap { NSAttributedString(rtf: $0, documentAttributes: nil) }.map(LetterText.adopt)
        default: return super.readSelection(from: pasteboard, type: type)
        }
        guard var blocks, !blocks.isEmpty else { return false }
        let range = rangeForUserTextChange
        guard range.location != NSNotFound else { return false }
        // Una riga sola entra nel paragrafo in cui si è.
        if blocks.count == 1, blocks[0].paragraph.kind != .divider { blocks[0].paragraph = paragraph(at: range.location) }
        let new = LetterText.attributed(blocks, scale: scale)
        edit(range, new) { $0.replaceCharacters(in: range, with: new) }
        setSelectedRange(NSRange(location: range.location + new.length, length: 0))
        return true
    }
}
