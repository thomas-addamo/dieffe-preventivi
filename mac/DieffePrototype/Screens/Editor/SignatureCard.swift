import SwiftUI

/// Firma del cliente: chiusa di partenza, come oggi. Aperta, tutto quello che il sito
/// registra quando il cliente accetta o rifiuta dal link.
struct SignatureCard: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let model: QuoteEditorModel
    @State private var isOpen = false
    @State private var confirmRevoke = false

    private var signature: EditorSignature? { model.head.signature }
    private var status: QuoteStatus { model.head.status }
    private var isRefusal: Bool { signature.map { !$0.accepted } ?? (status == .rejected) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion)) { isOpen.toggle() }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "signature").foregroundStyle(.secondary)
                    Text(isRefusal ? "Risposta del cliente" : "Firma del cliente").font(.df(.headline))
                    Spacer()
                    Text(summary).font(.df(.callout)).foregroundStyle(.secondary)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                        .rotationEffect(.degrees(isOpen ? 180 : 0))
                        .frame(width: 26)
                }
                .padding(.leading, 14)
                .padding(.trailing, 8)
                .frame(height: 46)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityHint(isOpen ? "Chiude i dettagli" : "Apre i dettagli")
            if isOpen {
                Hairline()
                VStack(alignment: .leading, spacing: 14) {
                    if let signature { details(signature) } else {
                        Text(status == .accepted
                             ? "Accettato senza firma digitale: lo stato è stato impostato a mano."
                             : "Il cliente firma dal link che gli mandi. Quando lo fa, qui trovi nome, data e firma.")
                            .foregroundStyle(.secondary)
                    }
                    if signature != nil, model.canRevokeSignature {
                        HStack(spacing: 12) {
                            Button(isRefusal ? "Annulla rifiuto…" : "Annulla accettazione…", systemImage: "arrow.uturn.backward", role: .destructive) { confirmRevoke = true }
                                .buttonStyle(.glass)
                            Text("Il preventivo torna «Inviato».").font(.df(.footnote)).foregroundStyle(.secondary)
                        }
                    }
                }
                .font(.df(.callout))
                .padding(14)
                .transition(.opacity)
            }
        }
        .background(Theme.cardFill)
        .clipShape(.rect(cornerRadius: Theme.cardRadius))
        .overlay(RoundedRectangle(cornerRadius: Theme.cardRadius).strokeBorder(Theme.hairline, lineWidth: 0.5))
        .alert(isRefusal ? "Annullare il rifiuto?" : "Annullare l'accettazione?", isPresented: $confirmRevoke) {
            Button(isRefusal ? "Annulla il rifiuto" : "Annulla l'accettazione", role: .destructive) {
                withAnimation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion)) { model.revokeSignature() }
            }
            Button("Lascia com'è", role: .cancel) {}
        } message: {
            Text("La firma si cancella e il link del cliente si disattiva: non si torna indietro. Per farlo firmare di nuovo crea un nuovo link.")
        }
    }

    private var summary: String {
        guard let signature else { return status == .accepted ? "Senza firma" : "Nessuna firma" }
        return signature.accepted ? "Accettato da \(signature.signerName)" : "Rifiutato da \(signature.signerName)"
    }

    private func details(_ signature: EditorSignature) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 32) {
                rows(signature).fixedSize()
                Spacer(minLength: 0)
                SignatureDrawing(signature: signature).frame(width: 300)
            }
            VStack(alignment: .leading, spacing: 14) {
                rows(signature)
                SignatureDrawing(signature: signature).frame(maxWidth: 300)
            }
        }
    }

    private func rows(_ signature: EditorSignature) -> some View {
        Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 22, verticalSpacing: 8) {
            row("Nome firmatario", signature.signerName)
            GridRow {
                Text("Azione").foregroundStyle(.secondary)
                Label(signature.accepted ? "Accettato" : "Rifiutato", systemImage: signature.accepted ? "checkmark.seal.fill" : "xmark.seal.fill")
                    .foregroundStyle(signature.accepted ? .green : .red)
            }
            row("Data e ora", signature.date.formatted(.dateTime.locale(Locale(identifier: "it_IT")).day().month(.wide).year().hour().minute()))
            if let email = signature.email { row("Email", email) }
            if let address = signature.ipAddress { row("Indirizzo IP", address) }
            if let consent = signature.ipConsent {
                row("Consenso IP", consent ? "✓ IP registrato con consenso esplicito" : "IP registrato senza consenso")
            }
            if let consent = signature.privacyConsent { row("Consenso privacy", consent ? "✓ Dato" : "Non dato") }
        }
    }

    private func row(_ title: String, _ value: String) -> some View {
        GridRow {
            Text(title).foregroundStyle(.secondary)
            Text(value).textSelection(.enabled)
        }
    }
}

/// Il disegno della firma, sempre su bianco: il tratto è nero.
private struct SignatureDrawing: View {
    private enum Drawing { case loading, image(CGImage), blank, missing }

    let signature: EditorSignature
    @State private var drawing = Drawing.loading

    var body: some View {
        Group {
            switch drawing {
            case .loading: Color.clear.frame(height: 110)
            case .image(let image):
                Image(decorative: image, scale: 2)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: 130)
                    .padding(12)
                    .background(.white, in: .rect(cornerRadius: 12))
                    .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(Theme.hairline, lineWidth: 0.5) }
                    .accessibilityElement()
                    .accessibilityLabel("Firma di \(signature.signerName)")
            case .blank:
                if signature.accepted {
                    Label("Il cliente ha accettato senza disegnare la firma.", systemImage: "signature")
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            case .missing:
                Label("La firma non si riesce a caricare.", systemImage: "wifi.slash").foregroundStyle(.secondary)
            }
        }
        .task(id: signature.image) { drawing = await load() }
    }

    private func load() async -> Drawing {
        guard let source = signature.image, let url = URL(string: source) else { return .blank }
        guard let data = url.scheme == "data" ? try? Data(contentsOf: url) : try? await URLSession.shared.data(from: url).0,
              let image = NSImage(data: data)?.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return url.scheme == "data" ? .blank : .missing }
        return image.hasInk ? .image(image) : .blank
    }
}

private extension CGImage {
    /// C'è almeno un punto scuro? Si guarda una copia ridotta (come su iPhone).
    var hasInk: Bool {
        let columns = 120, rows = max(1, Int(Double(height) / Double(max(width, 1)) * 120))
        var pixels = [UInt8](repeating: 0, count: columns * rows * 4)
        let drawn = pixels.withUnsafeMutableBytes { buffer in
            guard let context = CGContext(data: buffer.baseAddress, width: columns, height: rows, bitsPerComponent: 8, bytesPerRow: columns * 4,
                                          space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            context.draw(self, in: CGRect(x: 0, y: 0, width: columns, height: rows))
            return true
        }
        guard drawn else { return true }
        return stride(from: 0, to: pixels.count, by: 4).contains {
            pixels[$0 + 3] > 24 && min(pixels[$0], pixels[$0 + 1], pixels[$0 + 2]) < 200
        }
    }
}
