import AppKit

extension NSAttributedString.Key {
    /// Quello che conta davvero (`LetterDoc.Style`, `LetterDoc.Paragraph`): carattere,
    /// colori e rientri che si vedono si ricavano da qui.
    static let letterStyle = NSAttributedString.Key("it.dieffe.lettera.stile")
    static let letterParagraph = NSAttributedString.Key("it.dieffe.lettera.paragrafo")
}

/// Dal testo della lettera a quello che si vede, e ritorno. Il foglio sullo schermo
/// è ingrandito (`screen`), la pagina del PDF è in misura vera.
enum LetterText {
    /// Un punto della pagina sullo schermo, come sul sito.
    static let screen: CGFloat = 4 / 3
    static let attachment = "\u{FFFC}"

    static func attributes(_ style: LetterDoc.Style, _ paragraph: LetterDoc.Paragraph, scale: CGFloat) -> [NSAttributedString.Key: Any] {
        let kind = paragraph.kind
        let size = CGFloat(style.size ?? kind.size) * scale
        var result: [NSAttributedString.Key: Any] = [
            .letterStyle: style, .letterParagraph: paragraph,
            .font: font(style.family, bold: style.bold || kind.isHeading, italic: style.italic, size: size),
            .foregroundColor: color(style.color ?? (kind == .quote ? 0x475569 : 0x18181B)),
            .paragraphStyle: layout(paragraph, scale: scale),
        ]
        if style.underline { result[.underlineStyle] = NSUnderlineStyle.single.rawValue }
        if style.strike { result[.strikethroughStyle] = NSUnderlineStyle.single.rawValue }
        if let highlight = style.highlight { result[.backgroundColor] = color(highlight) }
        return result
    }

    static func color(_ hex: UInt32) -> NSColor {
        NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }

    /// I tre caratteri del PDF, che sul Mac ci sono già.
    static func font(_ family: LetterDoc.Family, bold: Bool, italic: Bool, size: CGFloat) -> NSFont {
        let (name, plain, slant) = switch family {
        case .sans: ("Helvetica", "", "Oblique")
        case .serif: ("Times", "-Roman", "Italic")
        case .mono: ("Courier", "", "Oblique")
        }
        let suffix = (bold ? "Bold" : "") + (italic ? slant : "")
        return NSFont(name: suffix.isEmpty ? name + plain : "\(name)-\(suffix)", size: size) ?? .systemFont(ofSize: size, weight: bold ? .bold : .regular)
    }

    /// Dove comincia il testo di un elenco o di una citazione.
    static func indent(_ paragraph: LetterDoc.Paragraph) -> CGFloat {
        switch paragraph.kind {
        case .bullet: 14 + 18 * CGFloat(paragraph.level)
        case .ordered: 18 + 18 * CGFloat(paragraph.level)
        case .quote: 12
        default: 0
        }
    }

    private static func layout(_ paragraph: LetterDoc.Paragraph, scale: CGFloat) -> NSParagraphStyle {
        let style = NSMutableParagraphStyle()
        style.alignment = switch paragraph.align {
        case .left: .left
        case .center: .center
        case .right: .right
        case .justify: .justified
        }
        style.firstLineHeadIndent = indent(paragraph) * scale
        style.headIndent = style.firstLineHeadIndent
        style.lineHeightMultiple = paragraph.kind.isHeading ? 1.08 : 1.25
        style.paragraphSpacing = (paragraph.kind.isList ? 3 : 6) * scale
        style.paragraphSpacingBefore = (paragraph.kind.isHeading ? 4 : paragraph.kind == .quote ? 3 : 0) * scale
        return style
    }

    @MainActor
    static func attributed(_ blocks: [LetterDoc.Block], scale: CGFloat) -> NSMutableAttributedString {
        let result = NSMutableAttributedString()
        for (index, block) in blocks.enumerated() {
            if block.paragraph.kind == .divider {
                result.append(divider(scale: scale))
            } else {
                for span in block.spans where !span.text.isEmpty {
                    result.append(NSAttributedString(string: span.text, attributes: attributes(span.style, block.paragraph, scale: scale)))
                }
            }
            if index < blocks.count - 1 {
                let style = block.spans.last?.style ?? .init()
                result.append(NSAttributedString(string: "\n", attributes: attributes(style, block.paragraph, scale: scale)))
            }
        }
        return result
    }

    @MainActor
    static func divider(scale: CGFloat) -> NSAttributedString {
        let attachment = NSTextAttachment()
        attachment.attachmentCell = DividerCell(scale: scale)
        let result = NSMutableAttributedString(string: Self.attachment, attributes: attributes(.init(), .init(kind: .divider), scale: scale))
        result.addAttribute(.attachment, value: attachment, range: NSRange(location: 0, length: result.length))
        return result
    }

    /// `trailing` è il tipo dell'ultima riga quando è vuota: lì non c'è testo che lo dica.
    static func blocks(_ text: NSAttributedString, trailing: LetterDoc.Paragraph) -> [LetterDoc.Block] {
        let string = text.string as NSString
        var blocks: [LetterDoc.Block] = []
        var start = 0
        repeat {
            let whole = string.paragraphRange(for: NSRange(location: start, length: 0))
            var end = whole.upperBound
            let hasBreak = end > whole.location && string.character(at: end - 1) == 10
            if hasBreak { end -= 1 }
            var block = LetterDoc.Block(paragraph: whole.length == 0 ? trailing : paragraph(text, at: whole.location))
            if block.paragraph.kind == .divider {
                if end - whole.location != 1 { block.paragraph.kind = .text }
            }
            if block.paragraph.kind != .divider, end > whole.location {
                text.enumerateAttribute(.letterStyle, in: NSRange(whole.location..<end)) { value, range, _ in
                    let piece = string.substring(with: range).replacing(attachment, with: "")
                    if !piece.isEmpty { block.spans.append(.init(text: piece, style: value as? LetterDoc.Style ?? .init())) }
                }
            }
            blocks.append(block)
            start = whole.upperBound
            if !hasBreak { break }
        } while true
        return blocks
    }

    static func paragraph(_ text: NSAttributedString, at location: Int) -> LetterDoc.Paragraph {
        guard location < text.length else { return .init() }
        return text.attribute(.letterParagraph, at: location, effectiveRange: nil) as? LetterDoc.Paragraph ?? .init()
    }

    /// Testo copiato da un'altra app: si tengono grassetto, corsivo, sottolineato,
    /// barrato, allineamento ed elenchi. Caratteri e colori restano quelli della lettera.
    static func adopt(_ text: NSAttributedString) -> [LetterDoc.Block] {
        let string = text.string as NSString
        var blocks: [LetterDoc.Block] = []
        string.enumerateSubstrings(in: NSRange(location: 0, length: string.length), options: .byParagraphs) { _, range, _, _ in
            var block = LetterDoc.Block()
            if range.length > 0, let style = text.attribute(.paragraphStyle, at: range.location, effectiveRange: nil) as? NSParagraphStyle {
                block.paragraph.align = switch style.alignment {
                case .center: .center
                case .right: .right
                case .justified: .justify
                default: .left
                }
                if let list = style.textLists.last {
                    block.paragraph.kind = list.isOrdered ? .ordered : .bullet
                    block.paragraph.level = min(style.textLists.count - 1, 3)
                }
            }
            text.enumerateAttributes(in: range) { attributes, piece, _ in
                let traits = (attributes[.font] as? NSFont)?.fontDescriptor.symbolicTraits ?? []
                let style = LetterDoc.Style(bold: traits.contains(.bold), italic: traits.contains(.italic),
                                            underline: (attributes[.underlineStyle] as? Int ?? 0) != 0,
                                            strike: (attributes[.strikethroughStyle] as? Int ?? 0) != 0)
                block.spans.append(.init(text: string.substring(with: piece).replacing(attachment, with: ""), style: style))
            }
            // Word e Safari mettono nel testo anche il segno dell'elenco: «⇥•⇥».
            if block.paragraph.kind.isList, let first = block.spans.first {
                block.spans[0].text = first.text.replacing(/^\t?[^\t]{1,4}\t/, with: "", maxReplacements: 1)
            }
            blocks.append(block)
        }
        return blocks
    }
}

private extension NSTextList {
    var isOrdered: Bool { ![.disc, .circle, .square, .hyphen, .box, .check, .diamond].contains(markerFormat) }
}

/// La linea di divisione, larga quanto la riga.
private final class DividerCell: NSTextAttachmentCell {
    private let scale: CGFloat

    init(scale: CGFloat) {
        self.scale = scale
        super.init(textCell: "")
    }

    @available(*, unavailable) required init(coder: NSCoder) { fatalError() }

    override func cellFrame(for textContainer: NSTextContainer, proposedLineFragment line: NSRect, glyphPosition: NSPoint, characterIndex: Int) -> NSRect {
        NSRect(x: 0, y: 0, width: max(line.width - glyphPosition.x - 1, 1), height: 10 * scale)
    }

    override func draw(withFrame frame: NSRect, in view: NSView?) {
        LetterText.color(0xD4D4D8).setFill()
        NSRect(x: frame.minX, y: frame.midY, width: frame.width, height: 0.75 * scale).fill()
    }

    override func draw(withFrame frame: NSRect, in view: NSView?, characterIndex: Int, layoutManager: NSLayoutManager) {
        draw(withFrame: frame, in: view)
    }
}

/// Disegna punti, numeri e la riga delle citazioni accanto al testo: nel testo non
/// ci sono, così il cursore non ci entra e Annulla non deve saperne nulla.
final class LetterLayoutManager: NSLayoutManager {
    var scale: CGFloat = 1
    var trailing = LetterDoc.Paragraph()

    override func drawBackground(forGlyphRange glyphs: NSRange, at origin: NSPoint) {
        super.drawBackground(forGlyphRange: glyphs, at: origin)
        guard let storage = textStorage else { return }
        let string = storage.string as NSString
        let visible = characterRange(forGlyphRange: glyphs, actualGlyphRange: nil)
        var number: [Int: Int] = [:]
        var start = 0
        while start < string.length {
            let range = string.paragraphRange(for: NSRange(location: start, length: 0))
            let paragraph = LetterText.paragraph(storage, at: range.location)
            count(paragraph, &number)
            if NSIntersectionRange(range, visible).length > 0 {
                let first = glyphIndexForCharacter(at: range.location)
                let font = storage.attribute(.font, at: range.location, effectiveRange: nil) as? NSFont
                let line = lineFragmentRect(forGlyphAt: first, effectiveRange: nil)
                if paragraph.kind == .quote {
                    let last = lineFragmentRect(forGlyphAt: max(first, glyphIndexForCharacter(at: range.upperBound - 1)), effectiveRange: nil)
                    bar(from: line.minY, to: last.maxY, at: origin)
                }
                marker(paragraph, number, font, baseline: line.minY + location(forGlyphAt: first).y, at: origin)
            }
            start = range.upperBound
        }
        // L'ultima riga vuota non ha caratteri.
        guard extraLineFragmentTextContainer != nil else { return }
        count(trailing, &number)
        let line = extraLineFragmentRect
        let font = LetterText.font(.sans, bold: false, italic: false, size: trailing.kind.size * scale)
        if trailing.kind == .quote { bar(from: line.minY, to: line.maxY, at: origin) }
        marker(trailing, number, font, baseline: line.maxY + font.descender, at: origin)
    }

    /// I numeri ripartono dopo un paragrafo che non è dell'elenco.
    private func count(_ paragraph: LetterDoc.Paragraph, _ number: inout [Int: Int]) {
        guard paragraph.kind.isList else { return number = [:] }
        number = number.filter { $0.key <= paragraph.level }
        if paragraph.kind == .ordered { number[paragraph.level, default: 0] += 1 } else { number[paragraph.level] = nil }
    }

    private func marker(_ paragraph: LetterDoc.Paragraph, _ number: [Int: Int], _ font: NSFont?, baseline: CGFloat, at origin: NSPoint) {
        guard paragraph.kind.isList, let font else { return }
        let text = paragraph.kind == .bullet ? "•" : "\(number[paragraph.level] ?? 1)."
        let x = origin.x + 18 * CGFloat(paragraph.level) * scale
        // Senza `usesLineFragmentOrigin` il punto è la linea di base: segno e testo stanno allineati.
        (text as NSString).draw(with: NSRect(x: x, y: origin.y + baseline, width: 0, height: 0), options: [],
                                attributes: [.font: font, .foregroundColor: LetterText.color(0x18181B)], context: nil)
    }

    private func bar(from top: CGFloat, to bottom: CGFloat, at origin: NSPoint) {
        LetterText.color(0xCBD5E1).setFill()
        NSRect(x: origin.x, y: origin.y + top, width: 2 * scale, height: bottom - top).fill()
    }
}
