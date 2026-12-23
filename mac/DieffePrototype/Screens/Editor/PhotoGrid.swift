import QuickLook
import SwiftUI
import UniformTypeIdentifiers

/// Le foto di una voce o del sopralluogo: si aggiungono dal «+» o trascinandole dal
/// Finder, un clic le ingrandisce.
struct PhotoGrid: View {
    let images: [ItemImage]
    let columns: Int
    let isReadOnly: Bool
    let add: ([URL]) async -> Void
    let remove: (ItemImage) -> Void

    @State private var isImporting = false
    @State private var isTargeted = false
    @State private var isWorking = false
    @State private var preview: URL?
    @State private var deleting: ItemImage?

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: columns), spacing: 8) {
            ForEach(images) { image in
                PhotoThumb(image: image, isReadOnly: isReadOnly, open: { open(image) }, remove: { deleting = image })
                    .transition(.opacity.combined(with: .scale(0.92)))
            }
            if !isReadOnly { addButton }
        }
        .overlay {
            if images.isEmpty, isReadOnly { Text("Nessuna foto.").font(.df(.callout)).foregroundStyle(.secondary) }
        }
        .frame(minHeight: images.isEmpty && isReadOnly ? 40 : nil)
        .animation(Motion.smooth, value: images)
        .dropDestination(for: URL.self) { urls, _ in
            guard !isReadOnly else { return false }
            send(urls.filter { UTType(filenameExtension: $0.pathExtension)?.conforms(to: .image) == true })
            return true
        } isTargeted: { isTargeted = $0 && !isReadOnly }
        .fileImporter(isPresented: $isImporting, allowedContentTypes: [.image], allowsMultipleSelection: true) { result in
            if let urls = try? result.get() { send(urls) }
        }
        .quickLookPreview($preview)
        .alert("Eliminare la foto?", isPresented: Binding { deleting != nil } set: { if !$0 { deleting = nil } }, presenting: deleting) { image in
            Button("Elimina", role: .destructive) { remove(image) }
            Button("Annulla", role: .cancel) {}
        } message: { _ in
            Text("Non si potrà recuperare.")
        }
    }

    private var addButton: some View {
        Button { isImporting = true } label: {
            RoundedRectangle(cornerRadius: Theme.photoRadius)
                .strokeBorder(isTargeted ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.secondary.opacity(0.4)), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                .overlay {
                    if isWorking { ProgressView().controlSize(.small) } else {
                        Image(systemName: "plus").font(.system(size: 16)).foregroundStyle(.secondary)
                    }
                }
                .aspectRatio(1, contentMode: .fit)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(isWorking)
        .accessibilityLabel("Aggiungi foto")
        .help("Aggiungi foto, o trascinale qui")
    }

    private func send(_ files: [URL]) {
        guard !files.isEmpty, !isWorking else { return }
        isWorking = true
        Task {
            await add(files)
            isWorking = false
        }
    }

    /// L'anteprima del Mac apre solo file che stanno sul Mac.
    private func open(_ image: ItemImage) {
        guard let url = image.url else { return }
        if url.isFileURL { return preview = url }
        Task {
            await Account.reporting {
                let file = URL.temporaryDirectory.appending(path: "foto-\(image.id).jpg")
                if !FileManager.default.fileExists(atPath: file.path) { try await URLSession.shared.data(from: url).0.write(to: file) }
                preview = file
            }
        }
    }
}

private struct PhotoThumb: View {
    let image: ItemImage
    let isReadOnly: Bool
    let open: () -> Void
    let remove: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: open) {
            Color.clear
                .aspectRatio(1, contentMode: .fit)
                .overlay { PhotoPicture(url: image.url, pixels: 320, tone: image.id) }
                .clipShape(.rect(cornerRadius: Theme.photoRadius))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .overlay(alignment: .topTrailing) {
            if hovering, !isReadOnly {
                Button("Elimina foto", systemImage: "xmark.circle.fill", action: remove)
                    .labelStyle(.iconOnly)
                    .buttonStyle(.plain)
                    .font(.system(size: 16))
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(.white, .black.opacity(0.55))
                    .padding(5)
            }
        }
        .onHover { hovering = $0 }
        .accessibilityLabel("Foto")
    }
}

/// Un'immagine del Mac o del server, rimpicciolita quanto basta e letta fuori dal filo
/// principale: con tante foto lo scorrimento resta fluido. Quelle inventate sono un colore.
struct PhotoPicture: View {
    let url: URL?
    let pixels: Int
    /// Sceglie il colore di quelle inventate.
    let tone: String
    var fills = true
    @State private var image: CGImage?
    @State private var failed = false
    private static let tones: [UInt32] = [0x8FA3B8, 0xB59E86, 0x93A88F, 0xA596B3, 0xB0A07A, 0x7F9FA8]

    var body: some View {
        Group {
            if url == nil {
                Rectangle().fill(Color(hex: Self.tones[tone.unicodeScalars.reduce(0) { $0 + Int($1.value) } % Self.tones.count]).gradient)
                    .overlay { Image(systemName: "photo").font(.system(size: fills ? 20 : 54)).foregroundStyle(.white.opacity(0.85)) }
            } else if let image {
                Image(decorative: image, scale: 1).resizable().aspectRatio(contentMode: fills ? .fill : .fit)
            } else {
                Rectangle().fill(.primary.opacity(0.06))
                    .overlay { if failed { Image(systemName: "photo.badge.exclamationmark").foregroundStyle(.secondary) } }
            }
        }
        .task(id: url) {
            guard let url else { return }
            image = await PhotoFile.thumbnail(url, pixels: pixels)
            failed = image == nil
        }
    }
}
