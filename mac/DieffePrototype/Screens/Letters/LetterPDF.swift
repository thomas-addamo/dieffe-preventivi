import AppKit
import SwiftUI

/// Il timbro, com'è nel PDF di oggi: riquadro a doppio filo color inchiostro.
struct CompanyStamp: View {
    private static let ink = Color(hex: 0x1E3A8A)
    var scale: CGFloat = 1
    private var company: CompanySettings { DataStore.shared.company }

    var body: some View {
        VStack(spacing: 1 * scale) {
            Text(company.name.uppercased()).font(.custom("Helvetica-Bold", fixedSize: 10.5 * scale)).kerning(0.6 * scale)
            Text(company.address).font(.custom("Helvetica", fixedSize: 7 * scale)).padding(.top, 1 * scale)
            Text("P.IVA \(company.vatNumber)").font(.custom("Helvetica-Bold", fixedSize: 7 * scale))
            Text("Tel. \(company.phone) · \(company.email)").font(.custom("Helvetica", fixedSize: 7 * scale))
        }
        .lineLimit(1)
        .fixedSize()
        .foregroundStyle(Self.ink)
        .padding(.vertical, 6 * scale)
        .padding(.horizontal, 12 * scale)
        .overlay(RoundedRectangle(cornerRadius: 4 * scale).strokeBorder(Self.ink, lineWidth: 0.6 * scale))
        .padding(2 * scale + 1.6 * scale)
        .overlay(RoundedRectangle(cornerRadius: 6 * scale).strokeBorder(Self.ink, lineWidth: 1.6 * scale))
        .opacity(0.92)
        .accessibilityElement()
        .accessibilityLabel("Timbro di \(company.name)")
    }
}

/// La pagina di prova della dimostrazione. Quella vera la fa il server, identica a oggi.
@MainActor
enum LetterPDF {
    private static let page = CGSize(width: 595, height: 842)
    private static let margin: CGFloat = 36
    private static let bottom: CGFloat = 842 - 52
    private static let blue = LetterText.color(0x1E40AF)
    private static let gray = LetterText.color(0x71717A)
    private static let black = LetterText.color(0x18181B)

    static func data(_ draft: LetterDraft, code: String) -> Data {
        let data = NSMutableData()
        var box = CGRect(origin: .zero, size: page)
        guard let consumer = CGDataConsumer(data: data as CFMutableData), let pdf = CGContext(consumer: consumer, mediaBox: &box, nil) else { return Data() }

        // Prima si impagina: serve sapere quante pagine sono.
        let storage = NSTextStorage(attributedString: LetterText.attributed(draft.body.blocks, scale: 1))
        let layout = LetterLayoutManager()
        layout.trailing = draft.body.blocks.last?.paragraph ?? .init()
        storage.addLayoutManager(layout)
        let top = drawHead(draft, code: code, measuring: true)
        var starts: [CGFloat] = []
        repeat {
            let y = starts.isEmpty ? top : margin
            let container = NSTextContainer(size: NSSize(width: page.width - margin * 2, height: bottom - y))
            container.lineFragmentPadding = 0
            layout.addTextContainer(container)
            layout.ensureLayout(for: container)
            starts.append(y)
        } while layout.glyphRange(for: layout.textContainers.last!).upperBound < layout.numberOfGlyphs && starts.count < 40

        let signature = ImageRenderer(content: Signature(draft: draft))
        var signatureSize = CGSize.zero
        signature.render { size, _ in signatureSize = size }
        let hasSignature = draft.hasStamp || !draft.signatory.isEmpty
        let end = starts.last! + layout.usedRect(for: layout.textContainers.last!).maxY + 28
        // La firma non si spezza: se non ci sta va su una pagina nuova.
        let ownPage = hasSignature && end + signatureSize.height > bottom
        let pages = starts.count + (ownPage ? 1 : 0)

        for index in 0..<pages {
            pdf.beginPDFPage(nil)
            pdf.saveGState()
            pdf.translateBy(x: 0, y: page.height)
            pdf.scaleBy(x: 1, y: -1)
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(cgContext: pdf, flipped: true)
            if index == 0 { drawHead(draft, code: code, measuring: false) }
            if index < starts.count {
                let glyphs = layout.glyphRange(for: layout.textContainers[index])
                layout.drawBackground(forGlyphRange: glyphs, at: NSPoint(x: margin, y: starts[index]))
                layout.drawGlyphs(forGlyphRange: glyphs, at: NSPoint(x: margin, y: starts[index]))
            }
            drawFoot(index + 1, of: pages)
            NSGraphicsContext.restoreGraphicsState()
            pdf.restoreGState()
            if hasSignature, index == pages - 1 {
                let y = ownPage ? margin : end
                signature.render { size, draw in
                    pdf.saveGState()
                    pdf.translateBy(x: page.width - margin - size.width, y: page.height - y - size.height)
                    draw(pdf)
                    pdf.restoreGState()
                }
            }
            pdf.endPDFPage()
        }
        pdf.closePDF()
        return data as Data
    }

    private struct Signature: View {
        let draft: LetterDraft
        var body: some View {
            VStack(spacing: 0) {
                if !draft.signatory.isEmpty {
                    Text(draft.signatory).font(.custom("Helvetica", fixedSize: 10)).foregroundStyle(Color(hex: 0x18181B)).padding(.bottom, draft.hasStamp ? 10 : 30)
                }
                if draft.hasStamp { CompanyStamp() } else { Rectangle().fill(Color(hex: 0xA1A1AA)).frame(width: 180, height: 0.75) }
            }
            .frame(minWidth: 200)
            .environment(\.colorScheme, .light)
        }
    }

    private static var company: CompanySettings { DataStore.shared.company }

    /// Scrive un testo e torna dove finisce.
    @discardableResult
    private static func write(_ text: String, _ size: CGFloat, bold: Bool = false, _ color: NSColor, x: CGFloat, y: CGFloat, width: CGFloat,
                              align: NSTextAlignment = .left, line: CGFloat = 1.2, measuring: Bool) -> CGFloat {
        let style = NSMutableParagraphStyle()
        style.alignment = align
        style.minimumLineHeight = size * line
        let string = NSAttributedString(string: text, attributes: [.font: LetterText.font(.sans, bold: bold, italic: false, size: size),
                                                                   .foregroundColor: color, .paragraphStyle: style])
        let height = ceil(string.boundingRect(with: NSSize(width: width, height: 2_000), options: [.usesLineFragmentOrigin, .usesFontLeading]).height)
        if !measuring { string.draw(with: NSRect(x: x, y: y, width: width, height: height), options: [.usesLineFragmentOrigin, .usesFontLeading]) }
        return y + height
    }

    /// Intestazione, luogo e data, destinatari, oggetto. Torna dove comincia il testo.
    @discardableResult
    private static func drawHead(_ draft: LetterDraft, code: String, measuring: Bool) -> CGFloat {
        let width = page.width - margin * 2
        var y = write(company.name, 15, bold: true, blue, x: margin, y: margin, width: 330, measuring: measuring) + 2
        for info in [company.address, "P.IVA \(company.vatNumber)", company.email, company.phone] {
            y = write(info, 8, gray, x: margin, y: y, width: 330, line: 1.4, measuring: measuring)
        }
        let right = write(code, 11, bold: true, blue, x: margin, y: margin, width: width, align: .right, measuring: measuring)
        write("Comunicazione", 8, gray, x: margin, y: right + 2, width: width, align: .right, measuring: measuring)
        y += 12
        if !measuring {
            blue.setFill()
            NSRect(x: margin, y: y, width: width, height: 2).fill()
        }
        y += 22
        let place = [draft.place.trimmingCharacters(in: .whitespaces), draft.day.map(Day.long) ?? Day.long(Day.today)].filter { !$0.isEmpty }.joined(separator: ", ")
        y = write(place, 9.5, black, x: margin, y: y, width: width, align: .right, measuring: measuring) + 14

        let recipients = draft.recipients.filter { !$0.name.isEmpty || !$0.salutation.isEmpty }
        let left = page.width - margin - 240
        for recipient in recipients {
            if !recipient.salutation.isEmpty { y = write(recipient.salutation, 9.5, gray, x: left, y: y, width: 240, measuring: measuring) }
            if !recipient.name.isEmpty { y = write(recipient.name, 10.5, bold: true, black, x: left, y: y, width: 240, measuring: measuring) }
            for line in recipient.address.split(separator: "\n") { y = write(String(line), 9.5, black, x: left, y: y, width: 240, measuring: measuring) }
            if !recipient.email.isEmpty { y = write(recipient.email, 9, gray, x: left, y: y, width: 240, measuring: measuring) }
            y += recipient.id == recipients.last?.id ? 18 : 8
        }
        if !draft.subject.isEmpty {
            write("Oggetto:", 10.5, bold: true, blue, x: margin, y: y, width: 52, measuring: measuring)
            y = write(draft.subject, 10.5, bold: true, black, x: margin + 52, y: y, width: width - 52, measuring: measuring) + 16
        }
        return y
    }

    private static func drawFoot(_ number: Int, of pages: Int) {
        let y = page.height - 22 - 9, width = page.width - margin * 2
        LetterText.color(0xE4E4E7).setFill()
        NSRect(x: margin, y: y - 5, width: width, height: 0.5).fill()
        write("\(company.name) — P.IVA \(company.vatNumber)", 7, gray, x: margin, y: y, width: width, measuring: false)
        write("Pagina \(number) di \(pages)", 7, gray, x: margin, y: y, width: width, align: .right, measuring: false)
    }
}
