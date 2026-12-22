import PDFKit
import SwiftUI

/// Anteprima del PDF: foglio grande con il lettore di sistema (zoom, selezione,
/// stampa). Nella dimostrazione la pagina è disegnata qui; quella vera è del server.
struct PDFPreviewSheet: View {
    @Environment(\.dismiss) private var dismiss
    private let code: String
    private let make: @MainActor () async throws -> URL
    @State private var document: PDFDocument?
    @State private var file: URL?
    @State private var problem: String?

    init(quote: QuoteEditorModel) {
        let code = quote.head.code
        self.code = code
        make = { DataStore.shared.isLive ? try await quote.export("pdf") : try Self.write(QuotePaper.pdf(for: quote.quote), code) }
    }

    init(letter: LetterRecord) {
        code = letter.code
        make = { try await LetterExport.file(letter) }
    }

    static func write(_ data: Data, _ code: String) throws -> URL {
        let file = URL.temporaryDirectory.appending(path: "\(code).pdf")
        try data.write(to: file)
        return file
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Anteprima del PDF").font(.df(.headline))
                    Text(DataStore.shared.isLive ? code : "\(code) · pagina di prova").font(.df(.footnote)).foregroundStyle(.secondary)
                }
                Spacer()
                Group {
                    Button("Salva…", systemImage: "arrow.down.document") { if let file { _ = FileSaver.save(file) } }
                    Button("Stampa", systemImage: "printer") { print() }
                    if let file { ShareLink(item: file) { Label("Condividi", systemImage: "square.and.arrow.up") } }
                }
                .buttonStyle(.glass)
                .disabled(document == nil)
                Button("Chiudi") { dismiss() }
                    .buttonStyle(.glassProminent)
                    .keyboardShortcut(.cancelAction)
            }
            .controlSize(.large)
            .padding(14)
            Divider()
            if let document { PDFReader(document: document) } else {
                VStack(spacing: 14) {
                    if let problem {
                        Text(problem).font(.df(.callout)).foregroundStyle(.secondary).multilineTextAlignment(.center)
                        Button("Riprova") { Task { await load() } }.buttonStyle(.glass)
                    } else {
                        ProgressView()
                        Text("Preparo il documento…").font(.df(.footnote)).foregroundStyle(.secondary)
                    }
                }
                .padding(40)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(minWidth: 720, idealWidth: 820, minHeight: 600, idealHeight: 860)
        .task { await load() }
    }

    private func load() async {
        problem = nil
        do {
            let file = try await make()
            guard let document = PDFDocument(url: file) else { throw ServerError.message("Il documento non si apre.", status: 0) }
            self.file = file
            self.document = document
        } catch { problem = error.localizedDescription }
    }

    private func print() {
        guard let document, let window = NSApp.keyWindow,
              let operation = document.printOperation(for: .shared, scalingMode: .pageScaleToFit, autoRotate: true) else { return }
        operation.runModal(for: window, delegate: nil, didRun: nil, contextInfo: nil)
    }
}

private struct PDFReader: NSViewRepresentable {
    let document: PDFDocument

    func makeNSView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.document = document
        return view
    }

    func updateNSView(_ view: PDFView, context: Context) {
        if view.document !== document { view.document = document }
    }
}

/// La pagina di prova.
private struct QuotePaper: View {
    let quote: EditorQuote

    @MainActor
    static func pdf(for quote: EditorQuote) -> Data {
        let data = NSMutableData()
        let renderer = ImageRenderer(content: QuotePaper(quote: quote).environment(\.colorScheme, .light))
        renderer.render { size, draw in
            var box = CGRect(origin: .zero, size: size)
            guard let consumer = CGDataConsumer(data: data as CFMutableData),
                  let context = CGContext(consumer: consumer, mediaBox: &box, nil) else { return }
            context.beginPDFPage(nil)
            draw(context)
            context.endPDFPage()
            context.closePDF()
        }
        return data as Data
    }

    private var included: [EditorSection] { quote.sections }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Dieffe").font(.dfSerif(size: 22, weight: .semibold))
                    Text("Ristrutturazioni").font(.system(size: 9)).foregroundStyle(.gray)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text(quote.code).font(.system(size: 11, weight: .semibold, design: .monospaced))
                    Text(Format.date(quote.createdAt)).font(.system(size: 9)).foregroundStyle(.gray)
                }
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(quote.title).font(.dfSerif(size: 18, weight: .semibold))
                Text([quote.clientName, quote.siteAddress].compactMap { $0 }.joined(separator: " · ")).foregroundStyle(.gray)
            }
            ForEach(included) { section in
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text("\(section.code) · \(section.title)\(section.isOptional ? " (opzionale)" : "")").fontWeight(.semibold)
                        Spacer()
                        Text(Format.currency(section.total)).fontWeight(.semibold)
                    }
                    .padding(.bottom, 3)
                    .overlay(alignment: .bottom) { Rectangle().fill(.gray.opacity(0.5)).frame(height: 0.5) }
                    ForEach(Array(section.items.enumerated()), id: \.element.id) { index, item in
                        HStack(alignment: .top, spacing: 8) {
                            Text("\(section.code).\(index + 1)").foregroundStyle(.gray).frame(width: 24, alignment: .leading)
                            Text(RichText.attributed(item.description)).frame(maxWidth: .infinity, alignment: .leading)
                            Text("\(ItalianNumber.string(item.quantity)) \(item.unit)").frame(width: 60, alignment: .trailing)
                            Text(Format.currency(item.total)).frame(width: 70, alignment: .trailing)
                        }
                    }
                }
            }
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(quote.notes)
                    Text(quote.paymentTerms)
                }
                .foregroundStyle(.gray)
                .frame(maxWidth: 270, alignment: .leading)
                Spacer()
                VStack(alignment: .trailing, spacing: 3) {
                    if quote.totals.discountAmount > 0 { Text("Sconto  \(Format.currency(-quote.totals.discountAmount))") }
                    Text("Imponibile  \(Format.currency(quote.totals.taxable))")
                    Text("IVA \(ItalianNumber.string(quote.vatRate))%  \(Format.currency(quote.totals.vat))")
                    Text("Totale  \(Format.currency(quote.totals.total))").font(.system(size: 13, weight: .bold)).padding(.top, 2)
                }
            }
            Spacer(minLength: 0)
        }
        .font(.system(size: 9.5))
        .foregroundStyle(.black)
        .monospacedDigit()
        .padding(40)
        .frame(width: 595)
        .frame(minHeight: 842, alignment: .top)
        .background(.white)
    }
}
