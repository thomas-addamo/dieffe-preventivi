import SwiftUI

/// «Nuovo preventivo»: titolo, cliente e cantiere, come oggi. Il resto si compila nell'editor.
struct NewQuoteSheet: View {
    @Environment(AppModel.self) private var model
    @State private var title = ""
    @State private var client: ClientPick?
    @State private var address = ""
    @State private var tried = false
    @State private var work = SheetWork()
    /// L'id del cliente, partendo dalla sua scheda.
    let clientID: String?

    init(client: String?) { clientID = client }

    private var cleanTitle: String { title.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        SheetFrame(title: "Nuovo preventivo", subtitle: "Bastano titolo e cliente: il resto si compila nell'editor.",
                   work: work, action: "Crea preventivo", submit: create) {
            SheetField(title: "Titolo", text: $title, prompt: "Es. Ristrutturazione appartamento",
                       error: tried && cleanTitle.isEmpty ? "Scrivi un titolo" : nil, takesFocus: true)
            ClientField(client: $client, address: $address)
            AddressField(client: client, address: $address)
        } extra: {
            Button("Importa da file…", systemImage: "square.and.arrow.down") { model.quoteSheet = .importFile }
                .buttonStyle(.glass)
                .help("Hai già il preventivo in un documento? L'IA ne ricava sezioni, voci e cliente")
        }
        .frame(width: 500)
        .onAppear {
            guard client == nil, let record = model.store.client(clientID) else { return }
            client = ClientPick(id: record.id, name: record.name)
            address = record.address ?? ""
        }
    }

    private func create() {
        tried = true
        guard !cleanTitle.isEmpty else { return }
        work.run {
            let id = try await model.createQuote(NewQuote(title: cleanTitle, client: client, address: address.trimmed ?? ""))
            model.openCreated(id, message: "\(model.quote(id)?.code ?? "Preventivo") creato", startsWriting: true)
        }
    }
}

extension DataStore {
    func address(of client: ClientPick) -> String { self.client(client.id)?.address ?? "" }
}

/// Il cliente in un foglio: si cerca, o se ne crea uno scrivendo il nome. Scegliendolo
/// il suo indirizzo passa al cantiere, se non se n'è già scritto un altro.
struct ClientField: View {
    @Environment(AppModel.self) private var model
    @Binding var client: ClientPick?
    @Binding var address: String
    var error: String?
    var canClear = true
    @State private var isOpen = false

    private var isNew: Bool { client != nil && client?.id == nil }

    var body: some View {
        FieldGroup(title: "Cliente", hint: isNew ? "Cliente nuovo: si crea insieme al preventivo" : nil, error: error) {
            Button { isOpen = true } label: {
                HStack(spacing: 8) {
                    Text(client?.name ?? "Scegli o crea un cliente")
                        .foregroundStyle(client == nil ? .secondary : .primary)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.up.chevron.down").font(.system(size: 10, weight: .semibold)).foregroundStyle(.secondary)
                }
                .font(.df(.body))
                .padding(.horizontal, 12)
                .frame(height: 36)
                .modifier(FieldShape(isFocused: isOpen, hasError: error != nil))
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Cliente: \(client?.name ?? "nessuno")")
            .roundPopover(isPresented: $isOpen) {
                ClientList(current: client, canClear: canClear) { picked in
                    let previous = client.map(model.store.address) ?? ""
                    if address.isEmpty || address == previous { address = picked.map(model.store.address) ?? "" }
                    client = picked
                    isOpen = false
                }
            }
        }
    }
}

struct AddressField: View {
    @Environment(AppModel.self) private var model
    let client: ClientPick?
    @Binding var address: String

    var body: some View {
        let known = client.map(model.store.address) ?? ""
        SheetField(title: "Indirizzo del cantiere", text: $address, prompt: "Via Roma 1, Torino",
                   hint: !address.isEmpty && address == known ? "Preso dalla scheda del cliente" : nil)
    }
}

// MARK: - Duplica

/// Copia per lo stesso cliente o per un altro, come oggi.
struct DuplicateQuoteSheet: View {
    @Environment(AppModel.self) private var model
    let id: String
    @State private var isOther = false
    @State private var title = ""
    @State private var client: ClientPick?
    @State private var address = ""
    @State private var tried = false
    @State private var work = SheetWork()

    var body: some View {
        let quote = model.quote(id)
        SheetFrame(title: "Duplica preventivo",
                   subtitle: "Sezioni e voci di \(quote?.code ?? "") passano in un nuovo preventivo in bozza, con un nuovo codice.",
                   work: work, action: "Duplica", submit: duplicate) {
            HStack(spacing: 10) {
                choice("Stesso cliente", quote?.clientName ?? "Nessun cliente", "person", isOn: !isOther) { isOther = false }
                choice("Un altro cliente", "Scegli o creane uno", "person.2", isOn: isOther) { isOther = true }
            }
            if isOther {
                VStack(alignment: .leading, spacing: 16) {
                    ClientField(client: $client, address: $address, error: tried && client == nil ? "Scegli il cliente per la copia" : nil, canClear: false)
                    AddressField(client: client, address: $address)
                }
                .transition(.opacity)
            }
            SheetField(title: "Titolo della copia", text: $title)
        } extra: {}
        .frame(width: 500)
        .onAppear { title = "\(quote?.title ?? "") (copia)" }
    }

    private func choice(_ title: String, _ detail: String, _ symbol: String, isOn: Bool, select: @escaping () -> Void) -> some View {
        Button { withAnimation(Motion.smooth, select) } label: {
            HStack(spacing: 10) {
                Image(systemName: symbol)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(isOn ? .white : .secondary)
                    .frame(width: 32, height: 32)
                    .background(isOn ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.primary.opacity(0.07)), in: .circle)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(.df(.callout).weight(.medium))
                    Text(detail).font(.df(.footnote)).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .padding(10)
            .background(isOn ? Color.accentColor.opacity(0.1) : .primary.opacity(0.04), in: .rect(cornerRadius: 14))
            .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(Color.accentColor, lineWidth: 1.5).opacity(isOn ? 1 : 0) }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private func duplicate() {
        tried = true
        guard !isOther || client != nil else { return }
        let clean = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let other = isOther ? client.map { (pick: $0, address: address.trimmed ?? "") } : nil
        work.run {
            let copy = try await model.duplicate(id, title: clean.isEmpty ? nil : clean, client: other)
            model.openCreated(copy, message: "Creato \(model.quote(copy)?.code ?? "")")
        }
    }
}
