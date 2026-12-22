import AppKit
import SwiftUI

/// Formattazione del campo in cui si sta scrivendo: la leggono la barretta sotto
/// la descrizione e il menu «Formato».
@Observable
@MainActor
final class RichFormatter {
    enum List { case bullet, ordered }

    fileprivate(set) var marks: RichText.Marks = []
    fileprivate(set) var list: List?
    fileprivate(set) var isActive = false
    @ObservationIgnored fileprivate weak var view: RichTextView?

    func toggle(_ mark: RichText.Marks) { view?.toggle(mark) }
    func toggle(_ list: List) { view?.toggle(list) }
    func clear() { view?.clearFormatting() }
}

/// Descrizione di una voce: si vede già formattata mentre si scrive e si salva
/// nel formato del sito (`RichText`). Anche bloccata usa la stessa vista, così
/// il testo non si sposta di un punto.
struct RichTextField: View {
    let label: String
    let placeholder: String
    @Binding var text: String
    let field: EditorField
    let focus: EditorFocus
    let isReadOnly: Bool
    let formatter: RichFormatter
    var onSubmit: () -> Void = {}
    var onTab: (_ forward: Bool) -> Void = { _ in }
    /// Tendina «Dai preventivi passati» e cosa fare a ogni lettera scritta.
    var matches: PastMatches?
    var onType: (NSTextView) -> Void = { _ in }

    var body: some View {
        RichTextRepresentable(label: label, text: $text, isReadOnly: isReadOnly, isFocused: focus.wrappedValue == field,
                              formatter: formatter, matches: matches, onType: onType, onSubmit: onSubmit, onTab: onTab) { gained in
            if gained { focus.wrappedValue = field } else if focus.wrappedValue == field { focus.wrappedValue = nil }
        }
        .focused(focus, equals: field)
        .overlay(alignment: .topLeading) {
            if text.isEmpty, !isReadOnly {
                Text(placeholder).foregroundStyle(.tertiary).allowsHitTesting(false).accessibilityHidden(true)
            }
        }
        .modifier(FieldBox(isFocused: !isReadOnly && focus.wrappedValue == field, isReadOnly: isReadOnly))
    }
}

private struct RichTextRepresentable: NSViewRepresentable {
    let label: String
    @Binding var text: String
    let isReadOnly: Bool
    let isFocused: Bool
    let formatter: RichFormatter
    let matches: PastMatches?
    let onType: (NSTextView) -> Void
    let onSubmit: () -> Void
    let onTab: (Bool) -> Void
    let onFocus: (Bool) -> Void

    func makeNSView(context: Context) -> RichTextView {
        let view = RichTextView(usingTextLayoutManager: false)
        view.configure()
        view.load(text)
        return view
    }

    func updateNSView(_ view: RichTextView, context: Context) {
        view.onChange = { text = $0 }
        view.onSubmit = onSubmit
        view.onTab = onTab
        view.onFocus = onFocus
        view.formatter = formatter
        view.matches = matches
        view.onType = onType
        view.setAccessibilityLabel(label)
        if view.isEditable == isReadOnly { view.isEditable = !isReadOnly }
        // Cambiato da fuori (Annulla, preventivi passati, assistente), non da chi scrive.
        if view.source != text { view.load(text) }
        if isFocused, !isReadOnly, let window = view.window, window.firstResponder !== view {
            Task { if view.window?.firstResponder !== view { window.makeFirstResponder(view) } }
        }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: RichTextView, context: Context) -> CGSize? {
        guard let width = proposal.width, width.isFinite, width > 0 else { return nil }
        return CGSize(width: width, height: nsView.height(forWidth: width))
    }
}

private extension NSAttributedString.Key {
    static let marks = NSAttributedString.Key("it.dieffe.marks")
}

/// Il campo vero. Nel testo gli elenchi hanno il loro segno («•⇥», «1.⇥»):
/// dopo ogni modifica le righe si rileggono e si rimettono in ordine.
final class RichTextView: NSTextView, NSTextViewDelegate {
    fileprivate var onChange: (String) -> Void = { _ in }
    fileprivate var onSubmit: () -> Void = {}
    fileprivate var onTab: (Bool) -> Void = { _ in }
    fileprivate var onFocus: (Bool) -> Void = { _ in }
    fileprivate weak var formatter: RichFormatter?
    fileprivate weak var matches: PastMatches?
    fileprivate var onType: (NSTextView) -> Void = { _ in }
    /// L'ultimo testo caricato o mandato fuori.
    fileprivate private(set) var source = ""
    private var isLoading = false
    /// Altezze già calcolate per larghezza: durante un'animazione la stessa si chiede più volte.
    private var heights: [CGFloat: CGFloat] = [:]

    fileprivate func configure() {
        delegate = self
        drawsBackground = false
        isRichText = true
        importsGraphics = false
        usesFontPanel = false
        usesRuler = false
        allowsUndo = false // la storia è dell'editor
        isAutomaticQuoteSubstitutionEnabled = false
        isAutomaticDashSubstitutionEnabled = false // «- » deve restare un elenco
        isAutomaticTextReplacementEnabled = true
        allowedWritingToolsResultOptions = .plainText
        textContainerInset = .zero
        textContainer?.lineFragmentPadding = 0
        textContainer?.widthTracksTextView = true
        isVerticallyResizable = true
        isHorizontallyResizable = false
        autoresizingMask = [.width]
        typingAttributes = Self.attributes([], .plain)
    }

    // MARK: Aspetto

    private static let size: CGFloat = 15

    private static func attributes(_ marks: RichText.Marks, _ kind: RichText.Line.Kind) -> [NSAttributedString.Key: Any] {
        var font = NSFont.systemFont(ofSize: size, weight: marks.contains(.bold) ? .semibold : .regular)
        if marks.contains(.italic) {
            font = NSFont(descriptor: font.fontDescriptor.withSymbolicTraits(font.fontDescriptor.symbolicTraits.union(.italic)), size: size) ?? font
        }
        let paragraph = NSMutableParagraphStyle()
        if kind != .plain {
            let indent: CGFloat = if case .ordered(let number) = kind { number > 9 ? 30 : 21 } else { 16 }
            paragraph.headIndent = indent
            paragraph.tabStops = [NSTextTab(textAlignment: .left, location: indent)]
        }
        var attributes: [NSAttributedString.Key: Any] = [
            .font: font, .foregroundColor: NSColor.labelColor, .paragraphStyle: paragraph, .marks: marks.rawValue,
        ]
        if marks.contains(.underline) { attributes[.underlineStyle] = NSUnderlineStyle.single.rawValue }
        if marks.contains(.strike) { attributes[.strikethroughStyle] = NSUnderlineStyle.single.rawValue }
        return attributes
    }

    private static func prefix(_ kind: RichText.Line.Kind) -> String {
        switch kind {
        case .plain: ""
        case .bullet: "•\t"
        case .ordered(let number): "\(number).\t"
        }
    }

    private static func render(_ lines: [RichText.Line]) -> NSAttributedString {
        let result = NSMutableAttributedString()
        for (index, line) in lines.enumerated() {
            result.append(NSAttributedString(string: prefix(line.kind), attributes: attributes([], line.kind)))
            for span in line.spans { result.append(NSAttributedString(string: span.text, attributes: attributes(span.marks, line.kind))) }
            if index < lines.count - 1 { result.append(NSAttributedString(string: "\n", attributes: attributes([], line.kind))) }
        }
        return result
    }

    fileprivate func height(forWidth width: CGFloat) -> CGFloat {
        if let height = heights[width] { return height }
        if heights.count > 40 { heights.removeAll(keepingCapacity: true) }
        let height = Self.height(attributedString(), width)
        heights[width] = height
        return height
    }

    private static func height(_ content: NSAttributedString, _ width: CGFloat) -> CGFloat {
        ceil(measurable(content).boundingRect(with: CGSize(width: width, height: .greatestFiniteMagnitude),
                                              options: [.usesLineFragmentOrigin, .usesFontLeading]).height)
    }

    /// Una riga vuota in fondo occupa posto anche lei.
    private static func measurable(_ content: NSAttributedString) -> NSAttributedString {
        guard content.length == 0 || content.string.hasSuffix("\n") else { return content }
        let text = NSMutableAttributedString(attributedString: content)
        text.append(NSAttributedString(string: "x", attributes: attributes([], .plain)))
        return text
    }

    /// Descrizioni già lette: chi misura mentre si ridimensiona non le rilegge ogni volta.
    private static let rendered: NSCache<NSString, NSAttributedString> = {
        let cache = NSCache<NSString, NSAttributedString>()
        cache.countLimit = 600
        return cache
    }()

    /// L'altezza che avrà una descrizione, senza creare il campo.
    static func height(of source: String, width: CGFloat) -> CGFloat {
        let key = source as NSString
        if let text = rendered.object(forKey: key) { return height(text, width) }
        let text = NSAttributedString(attributedString: render(RichText.lines(source)))
        rendered.setObject(text, forKey: key)
        return height(text, width)
    }

    /// Disegna una descrizione ferma con lo stesso motore del campo, senza crearlo.
    static func draw(_ source: String, width: CGFloat, dark: Bool, in context: CGContext) {
        let key = source as NSString
        let text = rendered.object(forKey: key) ?? NSAttributedString(attributedString: render(RichText.lines(source)))
        rendered.setObject(text, forKey: key)
        let storage = NSTextStorage(attributedString: text), manager = NSLayoutManager()
        let container = NSTextContainer(size: CGSize(width: width, height: .greatestFiniteMagnitude))
        container.lineFragmentPadding = 0
        manager.addTextContainer(container)
        storage.addLayoutManager(manager)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: true)
        NSAppearance(named: dark ? .darkAqua : .aqua)?.performAsCurrentDrawingAppearance {
            let glyphs = manager.glyphRange(for: container)
            manager.drawBackground(forGlyphRange: glyphs, at: .zero)
            manager.drawGlyphs(forGlyphRange: glyphs, at: .zero)
        }
        NSGraphicsContext.restoreGraphicsState()
    }

    // MARK: Testo ↔ righe

    /// Una riga com'è nel campo: dove comincia, quanto è lungo il segno, dove finisce.
    private struct Row {
        let start: Int
        let content: Int
        let end: Int
    }

    private func rows() -> [Row] {
        var start = 0
        return string.components(separatedBy: "\n").map { line in
            let length = (line as NSString).length
            let prefix = String(line.prefix(RichText.marker(of: line).prefix)) as NSString
            defer { start += length + 1 }
            return Row(start: start, content: start + prefix.length, end: start + length)
        }
    }

    private func readLines(_ rows: [Row]) -> [RichText.Line] {
        let text = attributedString()
        return rows.map { row in
            let kind = RichText.marker(of: text.attributedSubstring(from: NSRange(row.start..<row.end)).string).0
            var spans: [RichText.Span] = []
            text.enumerateAttribute(.marks, in: NSRange(row.content..<row.end)) { value, range, _ in
                let marks = RichText.Marks(rawValue: value as? Int ?? 0)
                let piece = text.attributedSubstring(from: range).string
                if spans.last?.marks == marks { spans[spans.count - 1].text += piece } else { spans.append(.init(text: piece, marks: marks)) }
            }
            return RichText.Line(kind: kind, spans: spans)
        }
    }

    fileprivate func load(_ newSource: String) {
        source = newSource
        let old = selectedRange()
        replaceAll(RichText.lines(newSource))
        setSelectedRange(NSRange(location: min(old.location, (string as NSString).length), length: 0))
        refreshFormatter()
    }

    private func replaceAll(_ lines: [RichText.Line]) {
        isLoading = true
        textStorage?.setAttributedString(Self.render(lines))
        isLoading = false
        if string.isEmpty { typingAttributes = Self.attributes([], .plain) }
        invalidateIntrinsicContentSize()
    }

    /// Rimette in ordine le righe (segni, numeri, rientri) tenendo il cursore
    /// dov'era, poi manda fuori il testo.
    private func settle(_ change: (inout [RichText.Line], _ selected: Range<Int>) -> Void = { _, _ in }) {
        let before = rows()
        var lines = readLines(before)
        let selection = selectedRange()
        let first = Self.row(of: selection.location, in: before)
        let last = Self.row(of: selection.upperBound, in: before)
        change(&lines, first..<last + 1)
        lines = RichText.renumbered(lines)

        let rendered = Self.render(lines)
        if !rendered.isEqual(to: attributedString()) {
            replaceAll(lines)
            let after = rows()
            func moved(_ location: Int, _ row: Int) -> Int {
                min(after[row].content + max(0, location - before[row].content), after[row].end)
            }
            let start = moved(selection.location, first)
            setSelectedRange(NSRange(start..<max(start, moved(selection.upperBound, last))))
        }
        let result = RichText.source(lines)
        if result != source {
            source = result
            onChange(result)
        }
        invalidateIntrinsicContentSize()
        refreshFormatter()
    }

    private static func row(of location: Int, in rows: [Row]) -> Int {
        rows.lastIndex { $0.start <= location } ?? 0
    }

    // MARK: Formattazione

    fileprivate func toggle(_ mark: RichText.Marks) {
        guard isEditable else { return }
        let range = selectedRange()
        if range.length == 0 {
            let marks = typingMarks.symmetricDifference(mark)
            typingAttributes = Self.attributes(marks, currentKind)
        } else {
            let remove = marks(in: range).contains(mark)
            setMarks(in: range) { remove ? $0.subtracting(mark) : $0.union(mark) }
        }
        refreshFormatter()
    }

    fileprivate func toggle(_ list: RichFormatter.List) {
        guard isEditable else { return }
        settle { lines, selected in
            let already = selected.allSatisfy { Self.list(lines[$0].kind) == list }
            for i in selected { lines[i].kind = already ? .plain : list == .bullet ? .bullet : .ordered(1) }
        }
    }

    /// Senza selezione ripulisce tutta la descrizione.
    fileprivate func clearFormatting() {
        guard isEditable else { return }
        let range = selectedRange()
        let all = range.length == 0
        if (string as NSString).length > 0 { setMarks(in: all ? NSRange(location: 0, length: (string as NSString).length) : range) { _ in [] } }
        settle { lines, selected in
            for i in all ? 0..<lines.count : selected { lines[i].kind = .plain }
        }
        typingAttributes = Self.attributes([], .plain)
        refreshFormatter()
    }

    private func setMarks(in range: NSRange, _ change: (RichText.Marks) -> RichText.Marks) {
        guard let textStorage else { return }
        textStorage.beginEditing()
        textStorage.enumerateAttribute(.marks, in: range) { value, piece, _ in
            textStorage.addAttribute(.marks, value: change(RichText.Marks(rawValue: value as? Int ?? 0)).rawValue, range: piece)
        }
        textStorage.endEditing()
        settle()
    }

    private var typingMarks: RichText.Marks { RichText.Marks(rawValue: typingAttributes[.marks] as? Int ?? 0) }

    private var currentKind: RichText.Line.Kind {
        let rows = rows()
        let row = rows[Self.row(of: selectedRange().location, in: rows)]
        return RichText.marker(of: (string as NSString).substring(with: NSRange(row.start..<row.end))).0
    }

    /// I segni presenti in tutta la selezione (gli «a capo» e i segni degli elenchi non contano).
    private func marks(in range: NSRange) -> RichText.Marks {
        var common: RichText.Marks = [.bold, .italic, .underline, .strike]
        var found = false
        for row in rows() {
            let start = max(row.content, range.location), end = min(row.end, range.upperBound)
            guard start < end else { continue }
            found = true
            attributedString().enumerateAttribute(.marks, in: NSRange(start..<end)) { value, _, _ in
                common.formIntersection(RichText.Marks(rawValue: value as? Int ?? 0))
            }
        }
        return found ? common : []
    }

    private static func list(_ kind: RichText.Line.Kind) -> RichFormatter.List? {
        switch kind {
        case .plain: nil
        case .bullet: .bullet
        case .ordered: .ordered
        }
    }

    private func refreshFormatter() {
        guard let formatter, formatter.view === self else { return }
        let range = selectedRange()
        let marks = range.length == 0 ? typingMarks : marks(in: range)
        let list = Self.list(currentKind)
        if formatter.marks != marks { formatter.marks = marks }
        if formatter.list != list { formatter.list = list }
    }

    // MARK: Cursore

    override func becomeFirstResponder() -> Bool {
        guard super.becomeFirstResponder() else { return false }
        guard isEditable else { return true }
        formatter?.view = self
        formatter?.isActive = true
        refreshFormatter()
        Task { if window?.firstResponder === self { onFocus(true) } }
        return true
    }

    override func resignFirstResponder() -> Bool {
        guard super.resignFirstResponder() else { return false }
        if formatter?.view === self {
            formatter?.view = nil
            formatter?.isActive = false
        }
        setSelectedRange(NSRange(location: selectedRange().location, length: 0))
        matches?.close()
        Task { if window?.firstResponder !== self { onFocus(false) } }
        return true
    }

    func textDidChange(_ notification: Notification) {
        // Un accento a metà (´ prima della e) non va toccato.
        guard !isLoading, !hasMarkedText() else { return }
        settle()
        onType(self)
    }

    func textViewDidChangeSelection(_ notification: Notification) {
        if !isLoading { refreshFormatter() }
    }

    /// Il cursore non entra mai nel segno dell'elenco.
    func textView(_ textView: NSTextView, willChangeSelectionFromCharacterRange old: NSRange, toCharacterRange new: NSRange) -> NSRange {
        guard !isLoading, new.length == 0 else { return new }
        guard let row = rows().last(where: { $0.start <= new.location }), new.location < row.content else { return new }
        let goingLeft = old.length == 0 && old.location == row.content && new.location == row.content - 1
        return NSRange(location: goingLeft && row.start > 0 ? row.start - 1 : row.content, length: 0)
    }

    // MARK: Tasti

    override func doCommand(by selector: Selector) {
        if let matches, matches.isOpen {
            switch selector {
            case #selector(moveDown(_:)) where matches.move(1): return
            case #selector(moveUp(_:)) where matches.move(-1): return
            case #selector(insertNewline(_:)) where matches.pickHighlighted(): return
            case #selector(insertTab(_:)) where matches.pickHighlighted(): return
            case #selector(cancelOperation(_:)): return matches.close()
            default: break
            }
        }
        switch selector {
        case #selector(insertNewline(_:)):
            let shift = NSApp.currentEvent?.modifierFlags.contains(.shift) == true
            returnPressed(breaksLine: shift)
        case #selector(insertNewlineIgnoringFieldEditor(_:)), #selector(insertLineBreak(_:)):
            returnPressed(breaksLine: true)
        case #selector(insertTab(_:)): onTab(true)
        case #selector(insertBacktab(_:)): onTab(false)
        case #selector(cancelOperation(_:)): window?.makeFirstResponder(nil)
        case #selector(deleteBackward(_:)):
            // All'inizio di una riga d'elenco: prima se ne va il segno.
            let range = selectedRange(), rows = rows()
            let row = rows[Self.row(of: range.location, in: rows)]
            if range.length == 0, row.content > row.start, range.location == row.content {
                settle { lines, selected in lines[selected.lowerBound].kind = .plain }
            } else {
                super.doCommand(by: selector)
            }
        default: super.doCommand(by: selector)
        }
    }

    /// Invio: voce nuova. Con ⇧ va a capo. In un elenco continua l'elenco, e
    /// su una riga vuota lo chiude.
    private func returnPressed(breaksLine: Bool) {
        let kind = currentKind
        guard kind != .plain else {
            if breaksLine { insertText("\n", replacementRange: selectedRange()) } else { onSubmit() }
            return
        }
        let rows = rows()
        let row = rows[Self.row(of: selectedRange().location, in: rows)]
        if row.content == row.end {
            settle { lines, selected in lines[selected.lowerBound].kind = .plain }
        } else {
            insertText("\n" + Self.prefix(kind), replacementRange: selectedRange())
        }
    }

    // Si incolla e si trascina sempre testo semplice.
    override var readablePasteboardTypes: [NSPasteboard.PasteboardType] { [.string] }
    override func paste(_ sender: Any?) { pasteAsPlainText(sender) }
}

// MARK: - Barretta

/// Sotto la descrizione mentre si scrive, con gli stessi comandi di oggi.
struct FormatBar: View {
    static let width: CGFloat = 218
    let formatter: RichFormatter

    var body: some View {
        HStack(spacing: 1) {
            button("Grassetto", "bold", "⌘B", isOn: formatter.marks.contains(.bold)) { formatter.toggle(.bold) }
            button("Corsivo", "italic", "⌘I", isOn: formatter.marks.contains(.italic)) { formatter.toggle(.italic) }
            button("Sottolineato", "underline", "⌘U", isOn: formatter.marks.contains(.underline)) { formatter.toggle(.underline) }
            button("Barrato", "strikethrough", "⇧⌘X", isOn: formatter.marks.contains(.strike)) { formatter.toggle(.strike) }
            separator
            button("Elenco puntato", "list.bullet", "⇧⌘8", isOn: formatter.list == .bullet) { formatter.toggle(.bullet) }
            button("Elenco numerato", "list.number", "⇧⌘7", isOn: formatter.list == .ordered) { formatter.toggle(.ordered) }
            separator
            button("Rimuovi formattazione", "eraser", nil, isOn: false) { formatter.clear() }
        }
        .fixedSize()
        .padding(.horizontal, 2)
        .frame(height: 30)
        .background(Theme.cardFill, in: .capsule)
        .overlay(Capsule().strokeBorder(.primary.opacity(0.14), lineWidth: 1))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Formattazione")
    }

    private var separator: some View {
        Rectangle().fill(Theme.hairline).frame(width: 1, height: 14).padding(.horizontal, 3)
    }

    private func button(_ title: String, _ symbol: String, _ keys: String?, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) { Label(title, systemImage: symbol) }
            .buttonStyle(FormatButtonStyle(isOn: isOn))
            .help(keys.map { "\(title) (\($0))" } ?? title)
            .accessibilityAddTraits(isOn ? .isSelected : [])
            .focusable(false) // non deve rubare il cursore al testo
    }
}

struct FormatButtonStyle: ButtonStyle {
    let isOn: Bool

    func makeBody(configuration: Configuration) -> some View { StyleBody(configuration: configuration, isOn: isOn) }

    private struct StyleBody: View {
        @Environment(\.isEnabled) private var isEnabled
        @State private var hovering = false
        let configuration: Configuration
        let isOn: Bool

        var body: some View {
            configuration.label
                .labelStyle(.iconOnly)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(isOn ? Color.accentColor : .primary)
                .frame(width: 26, height: 26)
                .background(isOn ? Color.accentColor.opacity(0.15) : .primary.opacity(configuration.isPressed ? 0.14 : hovering ? 0.08 : 0),
                            in: .circle)
                .contentShape(.rect)
                .opacity(isEnabled ? 1 : 0.35)
                .onHover { hovering = $0 }
        }
    }
}
