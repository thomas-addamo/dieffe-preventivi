import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Le foto prima di partire: JPEG, dritte e non più grandi di quanto serve (dal
/// telefono arrivano HEIC da 12 megapixel, che il server non accetta).
enum PhotoFile {
    @concurrent
    static func jpeg(_ url: URL, maxBytes: Int) async throws -> Data {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { throw unreadable(url) }
        for side in [2400, 1800, 1200] {
            let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
                                            kCGImageSourceThumbnailMaxPixelSize: side]
            guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { throw unreadable(url) }
            let data = NSMutableData()
            guard let output = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil) else { throw unreadable(url) }
            CGImageDestinationAddImage(output, image, [kCGImageDestinationLossyCompressionQuality: 0.85] as CFDictionary)
            guard CGImageDestinationFinalize(output) else { throw unreadable(url) }
            if data.length <= maxBytes { return data as Data }
        }
        throw ServerError.message("«\(url.lastPathComponent)» è troppo grande.", status: 0)
    }

    /// Un'immagine sul Mac o sul server.
    static func source(_ url: URL) async -> CGImageSource? {
        if url.isFileURL { return CGImageSourceCreateWithURL(url as CFURL, nil) }
        guard let (data, _) = try? await URLSession.shared.data(from: url) else { return nil }
        return CGImageSourceCreateWithData(data as CFData, nil)
    }

    @concurrent
    static func thumbnail(_ url: URL, pixels: Int) async -> CGImage? {
        guard let source = await source(url) else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: pixels,
        ] as CFDictionary)
    }

    private static func unreadable(_ url: URL) -> ServerError { .message("«\(url.lastPathComponent)» non si apre: non sembra una foto.", status: 0) }
}

/// I PDF del cantiere vanno direttamente nell'archivio dei file con la firma del
/// server, poi si registrano: come sul sito e sull'iPhone.
@MainActor
enum DocumentUpload {
    private struct Sign: Decodable, Sendable { let uploadUrl: String, fields: [String: String], maxBytes: Int }
    private struct Stored: Decodable { let public_id: String }
    private struct Link: Decodable, Sendable { let url: String }

    static func send(_ file: URL, name: String, to site: String) async throws {
        let data = try Data(contentsOf: file)
        let sign = try await Server.shared.send("POST", "\(site)/documents/sign", as: Sign.self)
        guard data.count <= sign.maxBytes else { throw ServerError.message("«\(name)» supera i \(sign.maxBytes / 1_048_576) MB.", status: 0) }
        guard let url = URL(string: sign.uploadUrl) else { throw ServerError.message("Caricamento non disponibile.", status: 0) }
        let form = MultipartForm(fields: sign.fields, file: data, name: name, type: "application/pdf")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 300
        request.setValue(form.contentType, forHTTPHeaderField: "Content-Type")
        let (reply, response) = try await URLSession.shared.upload(for: request, from: form.body)
        guard (response as? HTTPURLResponse)?.statusCode == 200, let stored = try? JSONDecoder().decode(Stored.self, from: reply) else {
            throw ServerError.message("Caricamento di «\(name)» non riuscito.", status: 0)
        }
        try await Server.shared.send("POST", "\(site)/documents", ["publicId": stored.public_id, "name": name])
    }

    /// Il file da aprire in anteprima: si scarica con un collegamento che dura poco.
    static func open(_ document: SiteDocument, site: String) async throws -> URL {
        let folder = URL.cachesDirectory.appending(path: "documenti-cantiere/\(document.id)", directoryHint: .isDirectory)
        let name = document.name.replacing("/", with: "-")
        let file = folder.appending(path: name.lowercased().hasSuffix(".pdf") ? name : name + ".pdf")
        if FileManager.default.fileExists(atPath: file.path) { return file }
        let link = try await Server.shared.get("/api/sites/\(site)/documents/\(document.id)/file?json=1", as: Link.self)
        guard let url = URL(string: link.url) else { throw ServerError.message("Il documento non si apre.", status: 0) }
        let (data, response) = try await URLSession.shared.data(from: url)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw ServerError.message("Il documento non si apre.", status: 0) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try data.write(to: file)
        return file
    }
}

/// Un modulo con un file, come quello di una pagina web.
struct MultipartForm {
    let contentType: String
    let body: Data

    init(fields: [String: String], file: Data, name: String, type: String) {
        let boundary = "dieffe-\(UUID().uuidString)"
        contentType = "multipart/form-data; boundary=\(boundary)"
        var body = Data()
        for (key, value) in fields {
            body.append(Data("--\(boundary)\r\nContent-Disposition: form-data; name=\"\(key)\"\r\n\r\n\(value)\r\n".utf8))
        }
        let name = name.replacing("\"", with: "")
        body.append(Data("--\(boundary)\r\nContent-Disposition: form-data; name=\"file\"; filename=\"\(name)\"\r\nContent-Type: \(type)\r\n\r\n".utf8))
        body.append(file)
        body.append(Data("\r\n--\(boundary)--\r\n".utf8))
        self.body = body
    }
}
