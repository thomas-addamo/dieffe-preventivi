import QuickLook
import SwiftUI
import UniformTypeIdentifiers

// Foto e documenti: si aggiungono con il pulsante o trascinandoli dal Finder.
// Nel prototipo restano sul Mac, in una cartella temporanea.

@MainActor
private enum Dropped {
    /// Una copia: il file trascinato può sparire o cambiare.
    static func copy(_ url: URL) -> URL? {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        let folder = URL.temporaryDirectory.appending(path: "dieffe-\(UUID().uuidString)")
        let copy = folder.appending(path: url.lastPathComponent)
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try FileManager.default.copyItem(at: url, to: copy)
            return copy
        } catch { return nil }
    }

    static func isType(_ url: URL, _ type: UTType) -> Bool { UTType(filenameExtension: url.pathExtension)?.conforms(to: type) == true }
}

/// Riquadro tratteggiato quando non c'è niente; si accende mentre si trascina.
private struct DropInvite: View {
    let symbol: String
    let text: String
    let isTargeted: Bool

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: symbol).font(.system(size: 28)).foregroundStyle(.tertiary)
            Text(text).font(.df(.callout)).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
        .padding(.horizontal, 20)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 44)
        .background(Color.accentColor.opacity(isTargeted ? 0.07 : 0), in: .rect(cornerRadius: Theme.cardRadius))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.cardRadius)
                .strokeBorder(isTargeted ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.quaternary), style: StrokeStyle(lineWidth: 1.2, dash: [6, 4]))
        }
    }
}

// MARK: - Foto

struct SitePhotos: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let entry: SiteEntry
    let canEdit: Bool
    let say: (String) -> Void
    /// Solo le foto di una fase; quelle aggiunte ora le vengono collegate.
    @State private var phase: String?
    @State private var viewed: SitePhoto?
    @State private var isImporting = false
    @State private var isTargeted = false

    private var photos: [SitePhoto] { entry.record.photos.filter { phase == nil || $0.phaseID == phase } }

    var body: some View {
        let photos = photos
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                if !entry.record.phases.isEmpty {
                    Menu {
                        Picker("Fase", selection: $phase) {
                            Text("Tutte le foto (\(entry.record.photos.count))").tag(String?.none)
                            Divider()
                            ForEach(entry.record.phases) { item in
                                Text("\(item.title) (\(entry.record.photos.filter { $0.phaseID == item.id }.count))").tag(Optional(item.id))
                            }
                        }
                        .pickerStyle(.inline)
                    } label: {
                        Label(title(phase) ?? "Tutte le foto (\(entry.record.photos.count))", systemImage: "line.3.horizontal.decrease")
                    }
                    .menuStyle(.button)
                    .buttonStyle(.glass)
                    .fixedSize()
                    .help("Filtra per fase")
                }
                Spacer()
                if canEdit {
                    Button("Aggiungi foto", systemImage: "plus") { isImporting = true }.buttonStyle(.glassProminent)
                }
            }
            .barControls()
            if photos.isEmpty {
                DropInvite(symbol: "photo.on.rectangle.angled", text: emptyText, isTargeted: isTargeted)
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 170, maximum: 260), spacing: 10)], spacing: 10) {
                    ForEach(photos) { photo in
                        PhotoTile(photo: photo, phase: title(photo.phaseID)) { viewed = photo }
                            .transition(.opacity)
                    }
                }
                .padding(isTargeted ? 6 : 0)
                .overlay { if isTargeted { RoundedRectangle(cornerRadius: Theme.cardRadius).strokeBorder(Color.accentColor, lineWidth: 2) } }
            }
        }
        .contentShape(.rect)
        .dropDestination(for: URL.self) { urls, _ in canEdit && add(urls) } isTargeted: { isTargeted = $0 && canEdit }
        .animation(Motion.resolve(Motion.snappy, reduceMotion: reduceMotion), value: isTargeted)
        .fileImporter(isPresented: $isImporting, allowedContentTypes: [.image], allowsMultipleSelection: true) { result in
            if let urls = try? result.get() { _ = add(urls) }
        }
        .sheet(item: $viewed) { photo in
            PhotoViewer(siteID: entry.id, order: photos.map(\.id), start: photo.id, canEdit: canEdit)
        }
    }

    private var emptyText: String {
        guard canEdit else { return "Nessuna foto." }
        guard let name = title(phase) else { return "Nessuna foto. Trascinale qui o usa «Aggiungi foto»." }
        return "Nessuna foto per questa fase. Trascinale qui o usa «Aggiungi foto»: verranno collegate a «\(name)»."
    }

    private func title(_ id: String?) -> String? { entry.record.phases.first { $0.id == id }?.title }

    private func add(_ urls: [URL]) -> Bool {
        let files = urls.filter { Dropped.isType($0, .image) }.compactMap(Dropped.copy)
        guard !files.isEmpty else {
            say("Qui vanno solo le foto")
            return false
        }
        let author = model.userName.components(separatedBy: " ").first ?? ""
        withAnimation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion)) {
            model.store.updateSite(entry.id) { site in
                site.photos.insert(contentsOf: files.map { SitePhoto(id: UUID().uuidString, phaseID: phase, author: author, date: .now, file: $0) }, at: 0)
            }
        }
        say(files.count == 1 ? "Foto aggiunta" : "\(files.count) foto aggiunte")
        return true
    }
}

/// L'immagine, rimpicciolita quanto basta e letta fuori dal filo principale:
/// con tante foto lo scorrimento resta fluido. Quelle finte sono un colore.
private struct PhotoImage: View {
    let photo: SitePhoto
    let pixels: Int
    var fills = true
    @State private var image: CGImage?
    private static let tones: [UInt32] = [0x8FA3B8, 0xB59E86, 0x93A88F, 0xA596B3, 0xB0A07A, 0x7F9FA8]

    var body: some View {
        Group {
            if photo.file == nil {
                let tone = Self.tones[abs(photo.caption?.unicodeScalars.reduce(0) { $0 + Int($1.value) } ?? 1) % Self.tones.count]
                Rectangle().fill(Color(hex: tone).gradient)
                    .overlay { Image(systemName: "photo").font(.system(size: fills ? 26 : 54)).foregroundStyle(.white.opacity(0.8)) }
            } else if let image {
                Image(decorative: image, scale: 1).resizable().aspectRatio(contentMode: fills ? .fill : .fit)
            } else {
                Rectangle().fill(.primary.opacity(0.06))
            }
        }
        .task(id: photo.id) {
            guard let file = photo.file else { return }
            image = await Self.load(file, pixels)
        }
    }

    @concurrent
    private static func load(_ url: URL, _ pixels: Int) async -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: pixels,
        ] as CFDictionary)
    }
}

private struct PhotoTile: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let photo: SitePhoto
    let phase: String?
    let open: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: open) {
            Color.clear
                .aspectRatio(1, contentMode: .fit)
                .overlay { PhotoImage(photo: photo, pixels: 520).scaleEffect(hovering && !reduceMotion ? 1.03 : 1) }
                .overlay(alignment: .bottomLeading) {
                    VStack(alignment: .leading, spacing: 1) {
                        if let text = photo.caption ?? phase { Text(text).fontWeight(.semibold).lineLimit(1) }
                        Text(photo.date.formatted(.dateTime.day().month(.abbreviated).locale(Locale(identifier: "it_IT")))).opacity(0.85)
                    }
                    .font(.df(.footnote))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.bottom, 8)
                    .padding(.top, 26)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(LinearGradient(colors: [.clear, .black.opacity(0.62)], startPoint: .top, endPoint: .bottom))
                }
                .clipShape(.rect(cornerRadius: Theme.photoRadius))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .animation(Motion.resolve(Motion.snappy, reduceMotion: reduceMotion), value: hovering)
        .accessibilityLabel(photo.caption ?? phase ?? "Foto di cantiere")
    }
}

/// La foto grande: frecce per scorrere, didascalia, fase, apri l'originale, elimina.
private struct PhotoViewer: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let siteID: String
    let canEdit: Bool
    @State private var order: [String]
    @State private var current: String
    @State private var caption = ""
    @State private var asksToDelete = false
    @FocusState private var writesCaption: Bool
    @FocusState private var viewing: Bool

    init(siteID: String, order: [String], start: String, canEdit: Bool) {
        self.siteID = siteID
        self.canEdit = canEdit
        _order = State(initialValue: order)
        _current = State(initialValue: start)
    }

    private var site: SiteRecord? { model.store.sites.first { $0.id == siteID } }
    private var index: Int { order.firstIndex(of: current) ?? 0 }

    var body: some View {
        if let photo = site?.photos.first(where: { $0.id == current }) {
            VStack(spacing: 14) {
                ZStack {
                    Color.black
                    PhotoImage(photo: photo, pixels: 2000, fills: false)
                        .id(photo.id)
                        .transition(.opacity)
                }
                .frame(height: 470)
                .clipShape(.rect(cornerRadius: 12))
                .overlay(alignment: .leading) { arrow("Foto precedente", "chevron.left", -1) }
                .overlay(alignment: .trailing) { arrow("Foto successiva", "chevron.right", 1) }
                .focusable()
                .focusEffectDisabled()
                .focused($viewing)
                .onKeyPress(.leftArrow) { go(-1) }
                .onKeyPress(.rightArrow) { go(1) }
                HStack(spacing: 10) {
                    TextField("Didascalia", text: $caption, prompt: Text(canEdit ? "Aggiungi una didascalia…" : "Senza didascalia"))
                        .textFieldStyle(.plain)
                        .labelsHidden()
                        .font(.df(.body))
                        .focused($writesCaption)
                        .disabled(!canEdit)
                        .modifier(FieldBox(isFocused: writesCaption, isReadOnly: !canEdit, quiet: false, horizontal: 12, vertical: 8))
                        .onSubmit { viewing = true }
                    if canEdit, let phases = site?.phases, !phases.isEmpty {
                        Picker("Fase della foto", selection: Binding { photo.phaseID } set: { id in update { $0.phaseID = id } }) {
                            Text("Nessuna fase").tag(String?.none)
                            Divider()
                            ForEach(phases) { Text($0.title).tag(Optional($0.id)) }
                        }
                        .labelsHidden()
                        .pickerStyle(.menu)
                        .buttonStyle(.glass)
                        .frame(maxWidth: 220)
                        .help("Fase della foto")
                    }
                }
                HStack(spacing: 10) {
                    if canEdit {
                        Button("Elimina…", role: .destructive) { asksToDelete = true }.buttonStyle(.glass).foregroundStyle(.red)
                    }
                    if let file = photo.file {
                        Button("Apri l'originale") { NSWorkspace.shared.open(file) }.buttonStyle(.glass)
                    }
                    Spacer()
                    Text("\(photo.author) · \(photo.date.formatted(.dateTime.day().month(.wide).year().hour().minute().locale(Locale(identifier: "it_IT")))) · \(index + 1) di \(order.count)")
                        .font(.df(.footnote))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Chiudi") { dismiss() }.buttonStyle(.glassProminent).keyboardShortcut(.cancelAction)
                }
                .controlSize(.large)
            }
            .padding(18)
            .frame(width: 820)
            .buttonBorderShape(.capsule)
            .task {
                caption = photo.caption ?? ""
                try? await Task.sleep(for: .milliseconds(120))
                viewing = true
            }
            .onChange(of: writesCaption) { _, now in if !now { saveCaption() } }
            .onDisappear { saveCaption() }
            .alert("Eliminare la foto?", isPresented: $asksToDelete) {
                Button("Elimina", role: .destructive, action: delete)
                Button("Annulla", role: .cancel) {}
            }
        }
    }

    private func arrow(_ title: String, _ symbol: String, _ step: Int) -> some View {
        Button { _ = go(step) } label: {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 40, height: 40)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.tint(.black.opacity(0.35)).interactive(), in: .circle)
        .accessibilityLabel(title)
        .padding(12)
        .opacity(order.indices.contains(index + step) ? 1 : 0)
        .help(title)
    }

    private func go(_ step: Int) -> KeyPress.Result {
        guard !writesCaption, order.indices.contains(index + step) else { return .ignored }
        saveCaption()
        let next = order[index + step]
        withAnimation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion)) { current = next }
        caption = site?.photos.first { $0.id == next }?.caption ?? ""
        return .handled
    }

    private func update(_ change: (inout SitePhoto) -> Void) {
        let id = current
        model.store.updateSite(siteID) { site in
            if let index = site.photos.firstIndex(where: { $0.id == id }) { change(&site.photos[index]) }
        }
    }

    private func saveCaption() {
        let clean = caption.trimmingCharacters(in: .whitespaces)
        update { $0.caption = clean.isEmpty ? nil : clean }
    }

    private func delete() {
        let id = current, position = index
        order.removeAll { $0 == id }
        if order.isEmpty { dismiss() } else {
            current = order[min(position, order.count - 1)]
            caption = site?.photos.first { $0.id == current }?.caption ?? ""
        }
        model.store.updateSite(siteID) { $0.photos.removeAll { $0.id == id } }
    }
}

// MARK: - Documenti

struct SiteDocuments: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let entry: SiteEntry
    let canEdit: Bool
    let say: (String) -> Void
    @State private var isImporting = false
    @State private var isTargeted = false
    @State private var preview: URL?
    @State private var renaming: SiteDocument?
    @State private var newName = ""
    @State private var deleteRequest: SiteDocument?
    /// Lo stesso limite di oggi.
    private static let maxBytes = 25_000_000

    var body: some View {
        let documents = entry.record.documents
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Permessi, progetti, contratti (PDF fino a 25 MB)").font(.df(.callout)).foregroundStyle(.secondary)
                Spacer()
                if canEdit {
                    Button("Aggiungi PDF", systemImage: "plus") { isImporting = true }.buttonStyle(.glassProminent).barControls()
                }
            }
            if documents.isEmpty {
                DropInvite(symbol: "doc.text", text: canEdit ? "Nessun documento. Trascina qui i PDF o usa «Aggiungi PDF»." : "Nessun documento.",
                           isTargeted: isTargeted)
            } else {
                VStack(spacing: 0) {
                    ForEach(documents) { document in
                        if document.id != documents.first?.id { Divider().padding(.leading, 56).padding(.trailing, 10) }
                        DocumentRow(document: document, canEdit: canEdit, open: { open(document) }, rename: {
                            newName = (document.name as NSString).deletingPathExtension
                            renaming = document
                        }, delete: { deleteRequest = document })
                        .transition(.opacity)
                    }
                }
                .listCard()
                .overlay { if isTargeted { RoundedRectangle(cornerRadius: Theme.cardRadius).strokeBorder(Color.accentColor, lineWidth: 2) } }
            }
        }
        .contentShape(.rect)
        .dropDestination(for: URL.self) { urls, _ in canEdit && add(urls) } isTargeted: { isTargeted = $0 && canEdit }
        .animation(Motion.resolve(Motion.snappy, reduceMotion: reduceMotion), value: isTargeted)
        .fileImporter(isPresented: $isImporting, allowedContentTypes: [.pdf], allowsMultipleSelection: true) { result in
            if let urls = try? result.get() { _ = add(urls) }
        }
        .quickLookPreview($preview)
        .alert("Rinomina documento", isPresented: Binding { renaming != nil } set: { if !$0 { renaming = nil } }, presenting: renaming) { document in
            TextField("Nome", text: $newName)
            Button("Rinomina") { rename(document) }
            Button("Annulla", role: .cancel) {}
        }
        .alert("Eliminare «\(deleteRequest?.name ?? "")»?",
               isPresented: Binding { deleteRequest != nil } set: { if !$0 { deleteRequest = nil } }, presenting: deleteRequest) { document in
            Button("Elimina", role: .destructive) { change { $0.documents.removeAll { $0.id == document.id } } }
            Button("Annulla", role: .cancel) {}
        } message: { _ in
            Text("Il documento non si potrà recuperare.")
        }
    }

    private func change(_ edit: (inout SiteRecord) -> Void) {
        withAnimation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion)) { model.store.updateSite(entry.id, edit) }
    }

    private func open(_ document: SiteDocument) { preview = document.file ?? SampleSites.placeholderPDF(document) }

    private func rename(_ document: SiteDocument) {
        let clean = newName.trimmingCharacters(in: .whitespaces)
        guard !clean.isEmpty else { return }
        change { site in
            if let index = site.documents.firstIndex(where: { $0.id == document.id }) { site.documents[index].name = clean + ".pdf" }
        }
    }

    private func add(_ urls: [URL]) -> Bool {
        let pdfs = urls.filter { Dropped.isType($0, .pdf) }
        guard !pdfs.isEmpty else {
            say("Qui vanno solo i PDF")
            return false
        }
        let author = model.userName.components(separatedBy: " ").first ?? ""
        let new = pdfs.compactMap(Dropped.copy).compactMap { file -> SiteDocument? in
            let bytes = (try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            guard bytes <= Self.maxBytes else { return nil }
            return SiteDocument(id: UUID().uuidString, name: file.lastPathComponent, bytes: bytes, author: author, date: .now, file: file)
        }
        change { $0.documents.insert(contentsOf: new, at: 0) }
        let skipped = pdfs.count - new.count
        say(skipped > 0 ? "\(Format.count(skipped, "PDF troppo grande", "PDF troppo grandi")): il limite è 25 MB"
            : Format.count(new.count, "documento aggiunto", "documenti aggiunti"))
        return !new.isEmpty
    }
}

private struct DocumentRow: View {
    let document: SiteDocument
    let canEdit: Bool
    let open: () -> Void
    let rename: () -> Void
    let delete: () -> Void
    @State private var hovering = false

    var body: some View {
        RowShell(isSelected: false) {
            HStack(spacing: 12) {
                Image(systemName: "doc.richtext")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(.red)
                    .frame(width: 34, height: 34)
                    .background(.red.opacity(0.1), in: .rect(cornerRadius: 9))
                VStack(alignment: .leading, spacing: 2) {
                    Text(document.name).font(.df(.body).weight(.medium)).lineLimit(1).truncationMode(.middle)
                    Text("\(Int64(document.bytes).formatted(.byteCount(style: .file).locale(Locale(identifier: "it_IT")))) · \(Format.date(document.date)) · \(document.author)")
                        .font(.df(.footnote))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                if canEdit {
                    HStack(spacing: 2) {
                        Button("Rinomina", systemImage: "pencil", action: rename).help("Rinomina")
                        Button("Elimina documento", systemImage: "trash", action: delete).help("Elimina")
                    }
                    .buttonStyle(RowIconButtonStyle())
                    .opacity(hovering ? 1 : 0)
                }
            }
            .padding(8)
        }
        .onTapGesture(perform: open)
        .onHover { hovering = $0 }
        .help("Mostra l'anteprima")
        .contextMenu {
            Button("Anteprima", systemImage: "eye", action: open)
            if canEdit {
                Button("Rinomina…", systemImage: "pencil", action: rename)
                Divider()
                Button("Elimina…", systemImage: "trash", role: .destructive, action: delete)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(.default, open)
    }
}
