import SwiftUI
import UniformTypeIdentifiers

/// Importa un preventivo da un documento: file → l'IA lo legge → si controlla → si crea.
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
    /// Quello che l'IA ha letto.
    @State private var found = NewQuote(title: "")
    @State private var reading: Task<Void, Never>?
    @State private var work = SheetWork()

    private var sections: [EditorSection] { found.sections }
    private var clientName: String { found.client?.name ?? "" }
    private var subtotal: Double { sections.reduce(0) { $0 + $1.total } }
    private var itemCount: Int { sections.reduce(0) { $0 + $1.items.count } }
    private var isKnown: Bool { found.client?.id != nil }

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
            if let problem = work.problem {
                Label(problem, systemImage: "exclamationmark.circle.fill")
                    .font(.df(.callout)).foregroundStyle(.red).fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: 10) {
                if step == .check {
                    Button("Cambia file") { withAnimation(Motion.smooth) { step = .pick } }.buttonStyle(.glass)
                }
                Spacer()
                if work.isBusy { ProgressView().controlSize(.small) }
                Button("Annulla", role: .cancel) { dismiss() }
                    .buttonStyle(.glass)
                    .keyboardShortcut(.cancelAction)
                Button("Crea preventivo", action: create)
                    .buttonStyle(.glassProminent)
                    .keyboardShortcut(.defaultAction)
                    .disabled(step != .check || work.isBusy)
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
            if let error { Label(error, systemImage: "exclamationmark.circle.fill").font(.df(.callout)).foregroundStyle(.red).fixedSize(horizontal: false, vertical: true) }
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
            if !model.store.isLive {
                Label("Nella dimostrazione la lettura è finta: qui sotto c'è un esempio, non il contenuto di «\(file)».", systemImage: "info.circle")
                    .font(.df(.footnote))
                    .foregroundStyle(Theme.extraInk)
                    .fixedSize(horizontal: false, vertical: true)
            }
            SheetField(title: "Titolo", text: $title)
            FieldGroup(title: "Cliente") {
                Picker("Cliente", selection: $clientChoice) {
                    if isKnown {
                        Text("Già in archivio: \(clientName)").tag(ClientChoice.existing)
                    } else if found.client != nil {
                        Text("Nuovo: \(clientName)").tag(ClientChoice.new)
                    }
                    Text("Nessun cliente").tag(ClientChoice.none)
                }
                .labelsHidden()
                .controlSize(.large)
                if !found.address.isEmpty { Text("Cantiere: \(found.address)").font(.df(.footnote)).foregroundStyle(.secondary) }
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
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url) else { return error = "Il file non si apre." }
        guard data.count <= 8 * 1024 * 1024 else { return error = "Il file è troppo grande: al massimo 8 MB." }
        error = nil
        file = url.lastPathComponent
        withAnimation(Motion.smooth) { step = .reading }
        reading = Task {
            do {
                found = try await model.store.readQuote(data, name: file)
                guard !Task.isCancelled else { return }
                title = found.title
                clientChoice = found.client == nil ? .none : isKnown ? .existing : .new
                withAnimation(Motion.smooth) { step = .check }
            } catch {
                guard !Task.isCancelled else { return }
                self.error = error.localizedDescription
                withAnimation(Motion.smooth) { step = .pick }
            }
        }
    }

    private func create() {
        guard step == .check else { return }
        var new = found
        new.title = title.trimmed ?? "Preventivo importato"
        if clientChoice == .none { new.client = nil }
        work.run {
            let id = try await model.createQuote(new)
            model.openCreated(id, message: "Preventivo importato: controlla le voci")
        }
    }
}

extension DataStore {
    /// L'IA legge un documento e ne ricava un preventivo da controllare.
    fileprivate func readQuote(_ file: Data, name: String) async throws -> NewQuote {
        guard isLive else {
            try await Task.sleep(for: .seconds(1.8))
            return NewQuote(title: (name as NSString).deletingPathExtension, client: ClientPick(id: clients.first { $0.name == "Elena Greco" }?.id, name: "Elena Greco"),
                            address: "Via Nizza 102, 10126 Torino (TO)", sections: Self.sampleImport())
        }
        guard allowsWriting() else {
            defer { Account.shared.notice = nil }
            throw ServerError.message(Account.shared.notice ?? "", status: 0)
        }
        let data = try await Server.shared.upload("/api/quotes/import", file, name: name, type: "application/octet-stream")
        guard let reply = try? JSONDecoder().decode(ImportReply.self, from: data) else {
            throw ServerError.message("Il server ha risposto in un modo che non riconosco.", status: 200)
        }
        return reply.quote
    }

    private static func sampleImport() -> [EditorSection] {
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

private struct ImportReply: Decodable {
    struct Parsed: Decodable {
        struct Client: Decodable { let name: String, address: String?, email: String?, phone: String?, vatNumber: String? }
        struct Section: Decodable { let title: String, description: String?, lumpSumPrice: Double?, items: [Item] }
        struct Item: Decodable { let description: String, unitOfMeasure: String, quantity: Double, unitPrice: Double, discount: Double? }
        let title: String, client: Client?, projectAddress: String?, vatRate: Double?, validUntil: String?, paymentTerms: String?, notes: String?
        let sections: [Section]
    }
    struct Match: Decodable { let id: String, name: String }
    let parsed: Parsed, matchedClient: Match?

    var quote: NewQuote {
        var new = NewQuote(title: parsed.title)
        new.client = matchedClient.map { ClientPick(id: $0.id, name: $0.name) } ?? parsed.client.map { ClientPick(name: $0.name) }
        if let client = parsed.client {
            new.clientDetails.name = client.name
            new.clientDetails.email = client.email ?? ""
            new.clientDetails.phone = client.phone ?? ""
            new.clientDetails.address = client.address ?? ""
            new.clientDetails.vatNumber = client.vatNumber ?? ""
        }
        new.address = parsed.projectAddress ?? parsed.client?.address ?? ""
        new.vatRate = parsed.vatRate
        new.validUntil = parsed.validUntil
        new.paymentTerms = parsed.paymentTerms
        new.notes = parsed.notes
        new.sections = parsed.sections.enumerated().map { index, section in
            EditorSection(id: newID(), code: index < QuoteOptions.sectionCodes.count ? QuoteOptions.sectionCodes[index] : "\(index + 1)", title: section.title,
                          detail: section.description, lumpSum: (section.lumpSumPrice ?? 0) > 0, lumpSumPrice: section.lumpSumPrice ?? 0,
                          items: section.items.map {
                              EditorItem(id: newID(), description: $0.description, unit: $0.unitOfMeasure, quantity: $0.quantity, unitPrice: $0.unitPrice,
                                         discount: $0.discount ?? 0)
                          })
        }
        return new
    }
}
