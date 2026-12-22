import SwiftUI
import UniformTypeIdentifiers

/// Importa un preventivo da un documento: file → l'IA lo legge → si controlla → si crea.
/// Nel prototipo la lettura è finta (sul server: `POST /api/quotes/import`).
struct ImportQuoteSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    private enum Step { case pick, reading, check }
    private enum ClientChoice: Hashable { case existing, new, none }

    private static let types: [UTType] = [.pdf, .commaSeparatedText, .plainText] + ["docx", "xlsx", "xls"].compactMap { UTType(filenameExtension: $0) }

    @State private var step = Step.pick
    @State private var file = ""
    @State private var error: String?
    @State private var isPicking = false
    @State private var isTargeted = false
    @State private var title = ""
    @State private var clientChoice = ClientChoice.existing
    @State private var sections: [EditorSection] = []
    @State private var reading: Task<Void, Never>?

    private let clientName = "Elena Greco"
    private let address = "Via Nizza 102, 10126 Torino (TO)"
    private var subtotal: Double { sections.reduce(0) { $0 + $1.total } }
    private var itemCount: Int { sections.reduce(0) { $0 + $1.items.count } }
    private var isKnown: Bool { model.store.clients.contains { $0.name == clientName } }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Importa preventivo da file").font(.dfSerif(size: 24)).accessibilityAddTraits(.isHeader)
                Text(step == .check ? "Controlla e crea: potrai cambiare tutto nell'editor." : "L'IA legge il documento e prepara sezioni, voci, prezzi e cliente.")
                    .font(.df(.callout)).foregroundStyle(.secondary)
            }
            switch step {
            case .pick: pick.transition(.opacity)
            case .reading: readingView.transition(.opacity)
            case .check: check.transition(.opacity)
            }
            HStack(spacing: 10) {
                if step == .check {
                    Button("Cambia file") { withAnimation(Motion.smooth) { step = .pick } }.buttonStyle(.glass)
                }
                Spacer()
                Button("Annulla", role: .cancel) { dismiss() }
                    .buttonStyle(.glass)
                    .keyboardShortcut(.cancelAction)
                Button("Crea preventivo", action: create)
                    .buttonStyle(.glassProminent)
                    .keyboardShortcut(.defaultAction)
                    .disabled(step != .check)
            }
            .controlSize(.large)
            .padding(.top, 4)
        }
        .padding(24)
        .frame(width: 580)
        .buttonBorderShape(.capsule)
        .dropDestination(for: URL.self) { urls, _ in
            guard step == .pick, let url = urls.first else { return false }
            read(url)
            return true
        } isTargeted: { isTargeted = $0 }
        .fileImporter(isPresented: $isPicking, allowedContentTypes: Self.types) { if let url = try? $0.get() { read(url) } }
        .onDisappear { reading?.cancel() }
    }

    private var pick: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button { isPicking = true } label: {
                DropInvite(symbol: "doc.viewfinder", text: "Trascina qui il file, o clicca per sceglierlo\nPDF, Word, Excel, CSV o testo, fino a 8 MB", isTargeted: isTargeted)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            if let error { Label(error, systemImage: "exclamationmark.circle.fill").font(.df(.callout)).foregroundStyle(.red) }
        }
    }

    private var readingView: some View {
        VStack(spacing: 12) {
            AssistantOrb(size: 44)
            Text("Leggo \(file)…").font(.df(.headline)).lineLimit(2).multilineTextAlignment(.center)
            Text("Con i documenti lunghi può volerci fino a un minuto.").font(.df(.callout)).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 170)
    }

    private var check: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label("Nel prototipo la lettura è finta: qui sotto c'è un esempio, non il contenuto di «\(file)».", systemImage: "info.circle")
                .font(.df(.footnote))
                .foregroundStyle(Theme.extraInk)
                .fixedSize(horizontal: false, vertical: true)
            SheetField(title: "Titolo", text: $title)
            FieldGroup(title: "Cliente") {
                Picker("Cliente", selection: $clientChoice) {
                    if isKnown { Text("Già in archivio: \(clientName)").tag(ClientChoice.existing) } else { Text("Nuovo: \(clientName)").tag(ClientChoice.new) }
                    Text("Nessun cliente").tag(ClientChoice.none)
                }
                .labelsHidden()
                .controlSize(.large)
                Text("Cantiere: \(address)").font(.df(.footnote)).foregroundStyle(.secondary)
            }
            FieldGroup(title: "\(Format.count(sections.count, "sezione", "sezioni")), \(Format.count(itemCount, "voce", "voci"))") {
                VStack(spacing: 0) {
                    ForEach(sections) { section in
                        HStack(spacing: 10) {
                            Text(section.code).font(.system(size: 12.5, weight: .semibold, design: .monospaced)).foregroundStyle(Color.accentColor)
                            Text(section.title).lineLimit(1)
                            Text(Format.count(section.items.count, "voce", "voci")).foregroundStyle(.secondary)
                            Spacer(minLength: 8)
                            Text(Format.currency(section.total)).monospacedDigit()
                        }
                        .padding(.vertical, 9)
                        Divider()
                    }
                    HStack {
                        Text("Imponibile").fontWeight(.semibold)
                        Spacer()
                        Text(Format.currency(subtotal)).monospacedDigit().fontWeight(.semibold)
                    }
                    .padding(.vertical, 9)
                }
                .font(.df(.callout))
                .padding(.horizontal, 14)
                .background(.primary.opacity(0.04), in: .rect(cornerRadius: 12))
            }
        }
    }

    private func read(_ url: URL) {
        let type = UTType(filenameExtension: url.pathExtension)
        guard let type, Self.types.contains(where: { type.conforms(to: $0) }) else { return error = "Questo tipo di file non si può importare." }
        let access = url.startAccessingSecurityScopedResource()
        let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        if access { url.stopAccessingSecurityScopedResource() }
        guard size <= 8 * 1024 * 1024 else { return error = "Il file è troppo grande: al massimo 8 MB." }
        error = nil
        file = url.lastPathComponent
        withAnimation(Motion.smooth) { step = .reading }
        reading = Task {
            try? await Task.sleep(for: .seconds(1.8))
            guard !Task.isCancelled else { return }
            title = url.deletingPathExtension().lastPathComponent
            sections = Self.sample()
            clientChoice = isKnown ? .existing : .new
            withAnimation(Motion.smooth) { step = .check }
        }
    }

    private func create() {
        guard step == .check else { return }
        let clean = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let id = model.createQuote(NewQuote(title: clean.isEmpty ? "Preventivo importato" : clean, clientName: clientChoice == .none ? nil : clientName,
                                            address: address, sections: sections))
        model.openCreated(id, message: "Preventivo importato: controlla le voci")
    }

    private static func sample() -> [EditorSection] {
        func item(_ text: String, _ unit: String, _ quantity: Double, _ price: Double) -> EditorItem {
            EditorItem(id: UUID().uuidString, description: text, unit: unit, quantity: quantity, unitPrice: price)
        }
        func section(_ code: String, _ title: String, _ items: [EditorItem]) -> EditorSection {
            EditorSection(id: UUID().uuidString, code: code, title: title, items: items)
        }
        return [
            section("A", "Demolizioni", [item("Rimozione di pavimento e battiscopa, con trasporto in discarica", "mq", 42, 18),
                                         item("Demolizione di un tramezzo tra cucina e soggiorno", "mq", 9, 45)]),
            section("B", "Pavimenti", [item("Posa di gres porcellanato 60 × 60 con colla e stuccatura", "mq", 42, 38),
                                       item("Battiscopa coordinato", "ml", 36, 9.5)]),
            section("C", "Tinteggiatura", [item("Due mani di idropittura lavabile su pareti e soffitti", "mq", 160, 8.5)]),
        ]
    }
}
