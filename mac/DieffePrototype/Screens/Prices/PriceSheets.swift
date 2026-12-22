import SwiftUI
import UniformTypeIdentifiers

/// I fogli del listino.
enum PriceSheet: Identifiable, Equatable {
    case new(category: String?), edit(String), importFile, report

    var id: String {
        switch self {
        case .new: "nuova"
        case .edit(let id): id
        case .importFile: "importa"
        case .report: "riordino"
        }
    }
}

struct PriceSheetView: View {
    @Environment(AppModel.self) private var model
    let sheet: PriceSheet

    var body: some View {
        switch sheet {
        case .new(let category): PriceForm(original: nil, category: category)
        case .edit(let id): PriceForm(original: model.store.price(id), category: nil)
        case .importFile: PriceImport()
        case .report: TidyReportSheet()
        }
    }
}

// MARK: - Voce

private struct PriceForm: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let original: PriceItem?
    @State private var draft: PriceItem
    @State private var price: String
    @State private var subcategory: String
    @State private var notes: String
    /// Finché non la si sceglie, la categoria segue la descrizione.
    @State private var hasCategory: Bool
    @State private var tried = false
    @State private var deleteRequest: String?

    init(original: PriceItem?, category: String?) {
        self.original = original
        let item = original ?? PriceItem(id: newID(), description: "", unit: "mq", price: 0,
                                         category: category ?? PriceCategory.fallback)
        _draft = State(initialValue: item)
        _price = State(initialValue: original.map { SheetNumber.text($0.price) } ?? "")
        _subcategory = State(initialValue: item.subcategory ?? "")
        _notes = State(initialValue: item.notes ?? "")
        _hasCategory = State(initialValue: original != nil || category != nil)
    }

    private var text: String { draft.description.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var amount: Double? { SheetNumber.parse(price.replacing("€", with: "")).flatMap { $0 >= 0 ? $0 : nil } }

    var body: some View {
        let twin = original == nil ? model.store.similarPrice(to: text, unit: draft.unit) : nil
        SheetFrame(title: original == nil ? "Nuova voce di listino" : "Modifica voce",
                   subtitle: original.map { "Codice \($0.code) · \($0.usage)" } ?? "Il codice lo assegna il catalogo da solo.",
                   action: original == nil ? "Aggiungi voce" : "Salva", submit: save) {
            SheetField(title: "Descrizione", text: $draft.description, prompt: "Es. Posa di gres porcellanato 60x60",
                       hint: twin.map { "Nel listino c'è già «\($0.description)», a \(Format.currency($0.price))." },
                       error: tried && text.isEmpty ? "Scrivi la descrizione" : nil, lines: 2...4, takesFocus: original == nil)
            HStack(alignment: .top, spacing: 14) {
                SheetField(title: "Prezzo unitario €", text: $price, prompt: "0,00",
                           error: tried && amount == nil ? "Scrivi un prezzo, es. 45,50" : nil,
                           // Di una voce che c'è già si cambia quasi sempre il prezzo.
                           takesFocus: original != nil)
                picker("Unità di misura", $draft.unit) {
                    ForEach(units, id: \.self) { Text($0).tag($0) }
                }
            }
            HStack(alignment: .top, spacing: 14) {
                picker("Categoria", Binding { draft.category } set: { choose($0) }) {
                    ForEach(PriceCategory.all) { Text($0.name).tag($0.name) }
                }
                SheetField(title: "Sottocategoria (facoltativa)", text: $subcategory, prompt: "Es. Gres e ceramica")
                    .overlay(alignment: .topTrailing) { suggestions.padding(.top, 27).padding(.trailing, 5) }
            }
            SheetField(title: "Note interne", text: $notes, prompt: "Non compaiono nei preventivi", lines: 1...3)
            VStack(spacing: 0) {
                toggle("Voce attiva", "Se la spegni resta qui, ma non si trova più dai preventivi", $draft.isActive)
                Divider().padding(.horizontal, 12)
                toggle("Fissa la voce", "Il riordino automatico non la elimina e non la unisce ad altre", $draft.isPinned)
            }
            .background(.primary.opacity(0.04), in: .rect(cornerRadius: 12))
        } extra: {
            if original != nil, model.isAdmin {
                Button("Elimina…", role: .destructive) { deleteRequest = draft.id }
                    .buttonStyle(.glass)
                    .foregroundStyle(.red)
            }
        }
        .frame(width: 560)
        .onChange(of: draft.description) { _, text in
            if !hasCategory { draft.category = PriceCategory.canonical(nil, description: text) }
        }
        .modifier(DeletePriceAlert(request: $deleteRequest) { id in
            dismiss()
            withAnimation(Motion.smooth) {
                guard model.store.allowsWriting() else { return }
                model.store.deletePrices([id])
                model.priceMessage = "Voce eliminata"
            }
        })
    }

    /// Un'unità scritta in un file importato può non essere tra quelle di sempre.
    private var units: [String] {
        QuoteOptions.units(with: draft.unit)
    }

    @ViewBuilder
    private var suggestions: some View {
        let names = model.store.subcategories(of: draft.category)
        if !names.isEmpty {
            Menu {
                ForEach(names, id: \.self) { name in Button(name) { subcategory = name } }
            } label: {
                Label("Sottocategorie già usate", systemImage: "chevron.down")
            }
            .menuStyle(.button)
            .menuIndicator(.hidden)
            .buttonStyle(RowIconButtonStyle())
            .fixedSize()
            .help("Sottocategorie già usate")
        }
    }

    private func picker(_ title: String, _ selection: Binding<String>, @ViewBuilder _ options: () -> some View) -> some View {
        FieldGroup(title: title) {
            Picker(title, selection: selection, content: options)
                .labelsHidden()
                .pickerStyle(.menu)
                .buttonStyle(.glass)
                .barControls()
                .frame(height: 36)
        }
    }

    private func toggle(_ title: String, _ detail: String, _ isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.df(.callout).weight(.medium))
                Text(detail).font(.df(.footnote)).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .toggleStyle(.switch)
        .controlSize(.small)
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
    }

    /// Le sottocategorie sono della loro categoria: cambiandola non valgono più.
    private func choose(_ category: String) {
        guard category != draft.category else { return }
        if model.store.subcategories(of: draft.category).contains(subcategory) { subcategory = "" }
        draft.category = category
        hasCategory = true
    }

    private func save() {
        tried = true
        guard !text.isEmpty, let amount else { return }
        func clean(_ text: String) -> String? {
            let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
            return text.isEmpty ? nil : text
        }
        draft.description = text
        draft.price = amount
        draft.subcategory = clean(subcategory)
        draft.notes = clean(notes)
        withAnimation(Motion.smooth) {
            guard model.store.savePrice(draft) else { return }
            model.savedPrice = draft.id
            model.priceMessage = original == nil ? "Voce aggiunta al catalogo" : "Voce aggiornata"
        }
        dismiss()
    }
}

// MARK: - Importa

private struct PriceImport: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var file: String?
    @State private var items: [PriceItem] = []
    @State private var duplicates = 0
    /// Quante ne importerà il server: l'anteprima può averne solo le prime.
    @State private var total = 0
    @State private var url: URL?
    @State private var work = SheetWork()
    @State private var error: String?
    @State private var isPicking = false
    @State private var isTargeted = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Importa voci").font(.dfSerif(size: 24)).accessibilityAddTraits(.isHeader)
                Text("Un file con le colonne **descrizione** e **prezzo**. Unità di misura e categoria sono facoltative: a catalogare e dare i codici ci pensa l'app.")
                    .font(.df(.callout)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Button { isPicking = true } label: {
                DropInvite(symbol: file == nil ? "square.and.arrow.down" : "doc.text",
                           text: file ?? "Trascina qui il file Excel o CSV, o clicca per sceglierlo", isTargeted: isTargeted)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            if let error = error ?? work.problem {
                Label(error, systemImage: "exclamationmark.circle.fill")
                    .font(.df(.callout)).foregroundStyle(.red).fixedSize(horizontal: false, vertical: true)
            }
            if !items.isEmpty { preview }
            HStack(spacing: 10) {
                Spacer()
                if work.isBusy { ProgressView().controlSize(.small) }
                Button("Annulla", role: .cancel) { dismiss() }
                    .buttonStyle(.glass)
                    .keyboardShortcut(.cancelAction)
                Button(items.isEmpty ? "Importa" : "Importa \(Format.count(total, "voce", "voci"))", action: add)
                    .buttonStyle(.glassProminent)
                    .keyboardShortcut(.defaultAction)
                    .disabled(items.isEmpty || work.isBusy)
            }
            .controlSize(.large)
        }
        .padding(24)
        .frame(width: 560)
        .buttonBorderShape(.capsule)
        .dropDestination(for: URL.self) { urls, _ in
            guard let url = urls.first else { return false }
            read(url)
            return true
        } isTargeted: { isTargeted = $0 }
        .fileImporter(isPresented: $isPicking, allowedContentTypes: [.commaSeparatedText, .init(filenameExtension: "xlsx") ?? .spreadsheet]) { result in
            if let url = try? result.get() { read(url) }
        }
        .onAppear {
            // Per gli screenshot: -DieffeImport /percorso/file.csv
            if let path = UserDefaults.standard.string(forKey: "DieffeImport") { read(URL(filePath: path)) }
        }
        .animation(Motion.smooth, value: items.count)
        .animation(Motion.smooth, value: error)
    }

    private var preview: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(total == 1 ? "Trovata 1 voce" : "Trovate \(total) voci", systemImage: "checkmark.circle.fill")
                .font(.df(.callout).weight(.semibold)).foregroundStyle(.green)
            VStack(spacing: 0) {
                ForEach(items.prefix(5)) { item in
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(item.description).lineLimit(1)
                            Text(item.category).font(.df(.footnote)).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 8)
                        Text("\(Format.currency(item.price)) / \(item.unit)").monospacedDigit().fixedSize()
                    }
                    .font(.df(.callout))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    if item.id != items.prefix(5).last?.id { Divider().padding(.horizontal, 12) }
                }
            }
            .background(.primary.opacity(0.04), in: .rect(cornerRadius: 12))
            if total > 5 {
                Text(total == 6 ? "… e un'altra" : "… e altre \(total - 5)").font(.df(.footnote)).foregroundStyle(.secondary).padding(.leading, 12)
            }
            if duplicates > 0 {
                Text(duplicates == 1 ? "1 sembra già nel listino: il prossimo riordino unirà il doppione."
                    : "\(duplicates) sembrano già nel listino: il prossimo riordino unirà i doppioni.")
                    .font(.df(.footnote)).foregroundStyle(Theme.extraInk)
            }
        }
    }

    private func read(_ url: URL) {
        file = url.lastPathComponent
        self.url = url
        error = nil
        if model.store.isLive {
            items = []
            // Lo legge il server, con le stesse regole di sempre: qui si vede cosa ha trovato.
            work.run {
                let found = try await model.store.importPrices(url, confirms: false)
                show(found.items, total: found.count)
            }
            return
        }
        do {
            let found = try PriceFile.read(url)
            show(found, total: found.count)
        } catch {
            items = []
            self.error = error.localizedDescription
        }
    }

    private func show(_ found: [PriceItem], total: Int) {
        items = found
        self.total = total
        let known = model.store.prices.map { ($0.unit, PriceText($0.description)) }
        duplicates = items.count { item in
            let text = PriceText(item.description)
            return known.contains { $0.0 == item.unit && $0.1.similarity(to: text) >= PriceText.same }
        }
    }

    private func add() {
        guard model.store.isLive, let url else { return addHere() }
        work.run {
            let done = try await model.store.importPrices(url, confirms: true)
            withAnimation(Motion.smooth) {
                model.priceMessage = done.count == 1 ? "1 voce importata e catalogata" : "\(done.count) voci importate e catalogate"
            }
            dismiss()
        }
    }

    private func addHere() {
        withAnimation(Motion.smooth) {
            model.store.setPrices(model.store.prices + items)
            model.priceMessage = items.count == 1 ? "1 voce importata e catalogata" : "\(items.count) voci importate e catalogate"
            model.savedPrice = items.first?.id
        }
        dismiss()
    }
}

// MARK: - Ultimo riordino

private struct TidyReportSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let report = model.store.priceReport {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Ultimo riordino del listino").font(.dfSerif(size: 24)).accessibilityAddTraits(.isHeader)
                    Text("\(report.summary.prefix(1).uppercased() + report.summary.dropFirst()) · \(Format.count(report.total, "voce", "voci")) nel catalogo")
                        .font(.df(.callout)).foregroundStyle(.secondary)
                }
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        if !report.merged.isEmpty {
                            group("Unite", report.merged.map { ($0.kept, "Al posto di: " + $0.removed.joined(separator: ", ")) })
                        }
                        if !report.deleted.isEmpty {
                            group("Eliminate perché non usate", report.deleted.map { ($0, nil) })
                        }
                    }
                }
                .scrollBounceBehavior(.basedOnSize)
                .frame(maxHeight: 380)
                .fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                Spacer()
                Button("Chiudi") { dismiss() }
                    .buttonStyle(.glassProminent)
                    .keyboardShortcut(.defaultAction)
            }
            .controlSize(.large)
        }
        .padding(24)
        .frame(width: 520)
        .buttonBorderShape(.capsule)
        .onExitCommand { dismiss() }
    }

    private func group(_ title: String, _ lines: [(String, String?)]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.df(.callout).weight(.semibold)).foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
                    if index > 0 { Divider().padding(.horizontal, 12) }
                    VStack(alignment: .leading, spacing: 1) {
                        Text(line.0).font(.df(.callout).weight(.medium))
                        if let detail = line.1 { Text(detail).font(.df(.footnote)).foregroundStyle(.secondary) }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .background(.primary.opacity(0.04), in: .rect(cornerRadius: 12))
        }
    }
}
