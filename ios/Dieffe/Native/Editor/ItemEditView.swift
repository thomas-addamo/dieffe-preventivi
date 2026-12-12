import PhotosUI
import SwiftUI

/// Scheda di una voce: descrizione formattata, quantità, unità, prezzo,
/// sconto, note, suggerimenti dell'AI e foto. Ogni modifica si salva da sola.
struct ItemEditView: View {
    @Environment(\.dismiss) private var dismiss
    let editor: QuoteEditorModel
    let itemID: String

    @State private var selection: TextSelection?
    @State private var aiWorking: AIAction?
    @State private var suggestion: PriceSuggestion?
    @State private var aiError: String?
    @State private var photoItems: [PhotosPickerItem] = []
    @State private var uploading = 0
    @State private var confirmDelete = false
    @State private var customUnit = false
    @State private var descriptionFirst = false
    @FocusState private var descriptionFocused: Bool

    private enum AIAction { case improve, price }

    private var item: QuoteItem? { editor.item(itemID) }
    private var editable: Bool { editor.isEditable }
    private static let italian = Locale(identifier: "it_IT")

    private func binding<T>(_ key: WritableKeyPath<QuoteItem, T>, _ fallback: T) -> Binding<T> {
        Binding(
            get: { item?[keyPath: key] ?? fallback },
            set: { value in editor.updateItem(itemID) { $0[keyPath: key] = value } }
        )
    }

    private var section: QuoteSection? {
        editor.sectionID(ofItem: itemID).flatMap { id in editor.quote?.sections.first { $0.id == id } }
    }

    private var itemCode: String? {
        guard let section, let index = section.items.firstIndex(where: { $0.id == itemID }) else { return nil }
        return "\(section.code).\(index + 1)"
    }

    var body: some View {
        NavigationStack {
            Form {
                if let item {
                    if !editable { lockSection }
                    // Voce nuova: prima si scrive cosa è; poi gli importi.
                    if descriptionFirst {
                        descriptionSection(item)
                        amountSection(item)
                    } else {
                        amountSection(item)
                        descriptionSection(item)
                    }
                    aiSection(item)
                    notesSection(item)
                    photoSection(item)
                    if editable {
                        Section {
                            DestructiveButton("Elimina voce", systemImage: "trash") { confirmDelete = true }
                        }
                    }
                } else {
                    ContentUnavailableView("Voce eliminata", systemImage: "trash")
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .dieffeInlineTitle(itemCode.map { "Voce \($0)" } ?? "Voce", subtitle: section?.title)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fine", systemImage: "checkmark") { dismiss() }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    if descriptionFocused {
                        formatBar
                    } else {
                        Spacer()
                        Button("Fine") { hideKeyboard() }
                            .font(.df(.body).weight(.semibold))
                    }
                }
            }
            .confirmationDialog("Eliminare questa voce?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Elimina voce", role: .destructive) {
                    dismiss()
                    Task { await editor.deleteItem(itemID) }
                }
            }
            .onChange(of: photoItems) { _, items in upload(items) }
        }
        .onAppear {
            if let item {
                customUnit = !QuoteOptions.units.contains(item.unitOfMeasure)
                if item.description.isEmpty && editable {
                    descriptionFirst = true
                    descriptionFocused = true
                }
            }
        }
    }

    private func hideKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }

    // MARK: Sola lettura

    /// Preventivo inviato, rifiutato o bloccato: si consulta la voce (e si
    /// scorre), con il motivo e il tasto per sbloccare se si può.
    private var lockSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                Label(editor.quote?.lock?.title ?? "Sola lettura", systemImage: "lock.fill")
                    .font(.df(.subheadline).weight(.semibold))
                    .foregroundStyle(.orange)
                Text(editor.canEdit
                     ? "Per cambiare questa voce sblocca il preventivo."
                     : "Il tuo profilo può consultare i preventivi ma non modificarli.")
                    .font(.df(.subheadline))
                    .foregroundStyle(.secondary)
                if editor.canEdit, editor.quote?.lock?.canUnlock == true {
                    Button {
                        Task { await editor.setLocked(false) }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "lock.open.fill")
                            Text("Sblocca e modifica")
                        }
                        .font(.df(.subheadline).weight(.semibold))
                        .foregroundStyle(.white)
                    }
                    .buttonStyle(.glassProminent)
                    .padding(.top, 2)
                }
            }
            .padding(.vertical, 4)
        }
    }

    // MARK: Descrizione

    private func descriptionSection(_ item: QuoteItem) -> some View {
        Section {
            if editable {
                TextEditor(text: binding(\.description, ""), selection: $selection)
                    .focused($descriptionFocused)
                    .frame(minHeight: 120)
                    .font(.df(.body))
                    .autoCorrect(binding(\.description, ""), .descriptions, active: editor.isEditable)
                if item.description.contains(where: { "*_~-".contains($0) }) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Come apparirà")
                            .font(.df(.footnote).weight(.semibold))
                            .foregroundStyle(.secondary)
                        Text(RichText.attributed(item.description))
                            .font(.df(.body))
                    }
                    .padding(.vertical, 2)
                }
            } else if item.description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text("Nessuna descrizione")
                    .font(.df(.body))
                    .foregroundStyle(.secondary)
            } else {
                Text(RichText.attributed(item.description))
                    .font(.df(.body))
                    .textSelection(.enabled)
                    .padding(.vertical, 4)
            }
        } header: { SwiftUI.Group {
            Text("Descrizione")
        }.font(.df(.headline)) } footer: { SwiftUI.Group {
            if editable {
                Text("Seleziona del testo e usa la barra sopra la tastiera per grassetto, corsivo, sottolineato, barrato ed elenchi.")
            }
        }.font(.df(.footnote)) }
    }

    private var formatBar: some View {
        HStack(spacing: 18) {
            ForEach(RichText.Style.allCases) { style in
                Button(style.label, systemImage: style.symbol) { apply(style) }
                    .labelStyle(.iconOnly)
            }
            Button("Elenco", systemImage: "list.bullet") { applyList() }
                .labelStyle(.iconOnly)
            Spacer()
            Button("Fine", systemImage: "keyboard.chevron.compact.down") { descriptionFocused = false }
                .labelStyle(.iconOnly)
        }
    }

    private func selectedRange(in text: String) -> Range<String.Index>? {
        guard case .selection(let range) = selection?.indices else { return nil }
        guard range.lowerBound >= text.startIndex, range.upperBound <= text.endIndex else { return nil }
        return range
    }

    private func apply(_ style: RichText.Style) {
        guard var text = item?.description else { return }
        let range = selectedRange(in: text)
        let newRange = RichText.toggle(style, in: &text, range: range)
        editor.updateItem(itemID) { $0.description = text }
        if let newRange { selection = TextSelection(range: newRange) }
    }

    private func applyList() {
        guard var text = item?.description else { return }
        RichText.toggleList(in: &text, range: selectedRange(in: text))
        editor.updateItem(itemID) { $0.description = text }
        selection = nil
    }

    // MARK: AI

    @ViewBuilder
    private func aiSection(_ item: QuoteItem) -> some View {
        let plain = RichText.plain(item.description).trimmingCharacters(in: .whitespacesAndNewlines)
        if editable && plain.count >= 3 {
            Section {
                HStack {
                    Button {
                        improve(plain)
                    } label: {
                        Label("Migliora testo", systemImage: "wand.and.stars")
                    }
                    Spacer()
                    Button {
                        suggestPrice(plain)
                    } label: {
                        Label("Suggerisci prezzo", systemImage: "eurosign.circle")
                    }
                }
                .buttonStyle(.borderless)
                .disabled(aiWorking != nil)
                .overlay {
                    if aiWorking != nil { ProgressView() }
                }

                if let suggestion {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("\(Format.currency(suggestion.unitPrice)) / \(suggestion.unitOfMeasure)")
                                .font(.df(.headline))
                                .monospacedDigit()
                            Spacer()
                            Text(suggestion.priceSource.capitalized)
                                .font(.df(.caption2).weight(.semibold))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(.purple.opacity(0.14), in: Capsule())
                                .foregroundStyle(.purple)
                        }
                        Text(suggestion.reasoning)
                            .font(.df(.footnote))
                            .foregroundStyle(.secondary)
                        HStack {
                            Button("Applica prezzo") { applySuggestion(suggestion, text: false) }
                            Spacer()
                            Button("Prezzo e testo") { applySuggestion(suggestion, text: true) }
                        }
                        .buttonStyle(.borderless)
                        .font(.df(.subheadline).weight(.semibold))
                    }
                }
                if let aiError {
                    Label(aiError, systemImage: "exclamationmark.triangle")
                        .font(.df(.footnote))
                        .foregroundStyle(.orange)
                }
            } header: { SwiftUI.Group {
                Label("Assistente AI", systemImage: "sparkles")
            }.font(.df(.headline)) }
        }
    }

    private func improve(_ text: String) {
        aiWorking = .improve
        aiError = nil
        Task {
            defer { aiWorking = nil }
            struct Response: Decodable { let improvedDescription: String }
            do {
                let r: Response = try await APIClient.shared.send("POST", "/api/ai/improve-description", json: ["description": text])
                editor.updateItem(itemID) { $0.description = r.improvedDescription }
            } catch {
                aiError = error.localizedDescription
            }
        }
    }

    private func suggestPrice(_ text: String) {
        aiWorking = .price
        aiError = nil
        Task {
            defer { aiWorking = nil }
            struct Response: Decodable { let suggestion: PriceSuggestion? }
            do {
                let r: Response = try await APIClient.shared.send("POST", "/api/ai/suggest-price", json: ["description": text])
                suggestion = r.suggestion
                if r.suggestion == nil { aiError = "Nessun suggerimento disponibile per questa descrizione." }
            } catch {
                aiError = error.localizedDescription
            }
        }
    }

    private func applySuggestion(_ s: PriceSuggestion, text: Bool) {
        editor.updateItem(itemID) {
            $0.unitPrice = s.unitPrice
            $0.unitOfMeasure = s.unitOfMeasure
            if let q = s.suggestedQuantity, q > 0, $0.quantity <= 1 { $0.quantity = q }
            if text { $0.description = s.improvedDescription }
        }
        customUnit = !QuoteOptions.units.contains(s.unitOfMeasure)
        suggestion = nil
    }

    // MARK: Importi

    private func amountSection(_ item: QuoteItem) -> some View {
        Section {
            HStack(alignment: .firstTextBaseline) {
                Text("Totale voce")
                    .font(.df(.headline))
                Spacer()
                Text(Format.currency(item.total))
                    .font(.df(.title2).weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(section?.lumpSum == true ? .secondary : .primary)
                    .strikethrough(section?.lumpSum == true)
                    .contentTransition(.numericText())
                    .animation(.default, value: item.total)
            }
            .padding(.vertical, 4)

            if editable {
                amountRow("Prezzo unitario") {
                    DecimalField(placeholder: "0,00", value: binding(\.unitPrice, 0), suffix: "€")
                }
                amountRow("Quantità") {
                    DecimalField(placeholder: "1", value: binding(\.quantity, 1), fractionDigits: 3)
                }
                Picker(selection: Binding(
                    get: { customUnit ? "__altro" : item.unitOfMeasure },
                    set: { value in
                        if value == "__altro" {
                            customUnit = true
                        } else {
                            customUnit = false
                            editor.updateItem(itemID) { $0.unitOfMeasure = value }
                        }
                    }
                )) {
                    ForEach(QuoteOptions.units, id: \.self) { Text($0).tag($0) }
                    Text("Altra…").tag("__altro")
                } label: {
                    Text("Unità di misura").font(.df(.body))
                }
                if customUnit {
                    amountRow("Unità") {
                        TextField("es. cad", text: binding(\.unitOfMeasure, "n°"))
                            .textInputAutocapitalization(.never)
                    }
                }
                amountRow("Sconto") {
                    DecimalField(placeholder: "0", value: Binding(
                        get: { item.discount },
                        set: { value in editor.updateItem(itemID) { $0.discount = min(100, max(0, value)) } }
                    ), fractionDigits: 2, suffix: "%")
                }
            } else {
                readRow("Prezzo unitario", Format.currency(item.unitPrice))
                readRow("Quantità", "\(item.quantity.formatted(.number.locale(Self.italian))) \(item.unitOfMeasure)")
                if item.discount > 0 {
                    readRow("Sconto", "\(item.discount.formatted(.number.locale(Self.italian)))%")
                }
            }
        } header: { SwiftUI.Group {
            Text("Importo")
        }.font(.df(.headline)) } footer: { SwiftUI.Group {
            if section?.lumpSum == true {
                Text("La sezione è a corpo: il totale della voce non si somma.")
            }
        }.font(.df(.footnote)) }
    }

    private func amountRow<Field: View>(_ label: String, @ViewBuilder field: () -> Field) -> some View {
        HStack(spacing: 12) {
            Text(label)
                .font(.df(.body))
                .layoutPriority(1)
            Spacer(minLength: 8)
            field()
                .font(.df(.body).weight(.semibold))
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: 170)
        }
        .frame(minHeight: 34)
    }

    private func readRow(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label).font(.df(.body))
            Spacer()
            Text(value)
                .font(.df(.body).weight(.semibold))
                .monospacedDigit()
        }
    }

    // MARK: Note

    @ViewBuilder
    private func notesSection(_ item: QuoteItem) -> some View {
        if editable {
            Section {
                TextField("Note", text: optionalText(binding(\.notes, nil)),
                          prompt: Text("Note interne o per il cliente (facoltative)"), axis: .vertical)
                    .font(.df(.body))
                    .lineLimit(1...6)
                    .autoCorrect(optionalText(binding(\.notes, nil)), .notes, active: editor.isEditable)
            } header: { SwiftUI.Group {
                Text("Note della voce")
            }.font(.df(.headline)) }
        } else if let notes = item.notes?.trimmingCharacters(in: .whitespacesAndNewlines), !notes.isEmpty {
            Section {
                Text(notes).font(.df(.body)).textSelection(.enabled)
            } header: { SwiftUI.Group {
                Text("Note della voce")
            }.font(.df(.headline)) }
        }
    }

    // MARK: Foto

    @ViewBuilder
    private func photoSection(_ item: QuoteItem) -> some View {
        if editable || !item.images.isEmpty {
        Section {
            if !item.images.isEmpty {
                ScrollView(.horizontal) {
                    HStack(spacing: 10) {
                        ForEach(item.images) { image in
                            AsyncImage(url: URL(string: image.cloudinaryUrl)) { phase in
                                if let img = phase.image {
                                    img.resizable().scaledToFill()
                                } else {
                                    Rectangle().fill(.quaternary).overlay { ProgressView() }
                                }
                            }
                            .frame(width: 96, height: 96)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .contextMenu {
                                if editable {
                                    DestructiveButton("Elimina foto", systemImage: "trash") {
                                        Task { await editor.deleteImage(image.id, from: itemID) }
                                    }
                                }
                            }
                        }
                    }
                }
                .scrollIndicators(.hidden)
            }
            if editable {
                PhotosPicker(selection: $photoItems, maxSelectionCount: 6, matching: .images) {
                    if uploading > 0 {
                        HStack { ProgressView(); Text("Caricamento di \(uploading) foto…") }
                    } else {
                        Label("Aggiungi foto", systemImage: "photo.badge.plus")
                    }
                }
                .disabled(uploading > 0)
            }
        } header: { SwiftUI.Group {
            Text("Foto")
        }.font(.df(.headline)) } footer: { SwiftUI.Group {
            if !item.images.isEmpty && editable { Text("Tieni premuta una foto per eliminarla.") }
        }.font(.df(.footnote)) }
        }
    }

    private func upload(_ items: [PhotosPickerItem]) {
        guard !items.isEmpty else { return }
        photoItems = []
        uploading = items.count
        Task {
            for pick in items {
                defer { uploading -= 1 }
                guard let data = try? await pick.loadTransferable(type: Data.self),
                      let jpeg = UIImage(data: data)?.resizedForUpload().jpegData(compressionQuality: 0.8) else { continue }
                await editor.addImage(to: itemID, data: jpeg)
            }
        }
    }
}

private extension UIImage {
    /// Il sito accetta al massimo 5 MB: 2400 px sul lato lungo bastano per il PDF.
    func resizedForUpload(maxSide: CGFloat = 2400) -> UIImage {
        let longest = max(size.width, size.height)
        guard longest > maxSide else { return self }
        let scale = maxSide / longest
        let target = CGSize(width: size.width * scale, height: size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: target, format: format).image { _ in draw(in: CGRect(origin: .zero, size: target)) }
    }
}
