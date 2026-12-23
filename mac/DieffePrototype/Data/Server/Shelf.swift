import CryptoKit
import Foundation

/// La copia dei dati su questo Mac, per quando manca la connessione: le ultime
/// risposte del server e tutti i preventivi. È cifrata, la chiave sta nel
/// Portachiavi, e uscendo dall'account si cancella.
@MainActor
final class Shelf {
    static let shared = Shelf()

    /// Un preventivo com'è sul server e, se non è ancora partito, come lo si è lasciato.
    struct Kept: Codable, Sendable {
        var saved: EditorQuote
        var places: [String: Int]
        var draft: EditorQuote?
        /// Com'era nell'elenco quando è stato scaricato: se cambia, si riscarica.
        var stamp = ""
        var date = Date.now
    }

    private var files: LocalFiles?
    private(set) var quotes: [String: Kept] = [:]
    /// Le voci già scritte, preventivo per preventivo: si preparano una volta sola.
    private var items: [String: [PastItem]] = [:]
    private var filling: Task<Void, Never>?

    private init() {}

    /// Guardando l'app con gli occhi di un altro non si conserva niente.
    private var active: LocalFiles? { Server.shared.isViewingAs ? nil : files }

    func open(_ source: DataSource) async {
        filling?.cancel()
        quotes = [:]
        items = [:]
        files = source.isLive ? SessionStore.localKey(source).map { LocalFiles(name: source.rawValue, key: $0) } : nil
        guard let files else { return }
        quotes = await files.quotes()
    }

    // MARK: Le risposte del server

    private static let paths: Set<String> = ["/api/app/home", "/api/app/clients", "/api/settings", "/api/sites", "/api/sites/archive",
                                             "/api/quotes/trash", "/api/notifications?limit=30", "/api/communications", "/api/users"]

    func remember(_ data: Data, for path: String) {
        if Self.paths.contains(path) || path.hasPrefix("/api/sites/") { active?.write(data, path) }
    }

    func recall(_ path: String) -> Data? { active?.read(path) }

    var hasData: Bool { active?.date("/api/app/home") != nil && recall("/api/app/clients") != nil }
    var dataDate: Date? { active?.date("/api/app/home") }

    /// I dati sono di chi è entrato: se è un altro, quelli di prima si buttano.
    func claim(_ userID: String) {
        guard let active else { return }
        let owner = active.read("owner").map { String(decoding: $0, as: UTF8.self) }
        if let owner, owner != userID { wipe() }
        if owner != userID { active.write(Data(userID.utf8), "owner") }
    }

    func wipe() {
        filling?.cancel()
        files?.wipe()
        quotes = [:]
        items = [:]
    }

    /// Aspetta che sia tutto scritto su disco.
    func finish() { files?.finish() }

    // MARK: Preventivi

    func keep(_ kept: Kept) {
        guard let active, let data = try? JSONEncoder().encode(kept) else { return }
        quotes[kept.saved.id] = kept
        items[kept.saved.id] = nil
        active.write(data, LocalFiles.quotePrefix + kept.saved.id)
    }

    func drop(_ id: String) {
        quotes[id] = nil
        items[id] = nil
        active?.remove(LocalFiles.quotePrefix + id)
    }

    func hasDraft(_ id: String) -> Bool { active != nil && quotes[id]?.draft != nil }

    /// Scarica con calma i preventivi e i cantieri nuovi o cambiati.
    func fill(_ list: [QuoteSummary], sites: [String]) {
        guard active != nil else { return }
        let known = Set(list.map(\.id))
        for id in quotes.keys where !known.contains(id) && quotes[id]?.draft == nil { drop(id) }
        filling?.cancel()
        let visit = DataStore.shared.visit
        filling = Task(priority: .utility) {
            @MainActor func goesOn() -> Bool {
                guard !Task.isCancelled, active != nil else { return false }
                return visit == DataStore.shared.visit && !Connection.shared.isOffline
            }
            for quote in list {
                let stamp = "\(quote.updatedAt.timeIntervalSince1970) \(quote.total) \(quote.status.rawValue) \(quote.title)"
                if let old = quotes[quote.id], old.draft != nil || (old.stamp == stamp && old.date.timeIntervalSinceNow > -86_400) { continue }
                guard goesOn() else { return }
                // Uno aperto con modifiche in corso si conserva da sé.
                if DataStore.shared.openedEditor(for: quote.id)?.hasUnsavedChanges == true { continue }
                if let detail = try? await Server.shared.get("/api/quotes/\(quote.id)", as: Wire.Detail.self), goesOn(), !hasDraft(quote.id) {
                    keep(.init(saved: detail.quote, places: detail.places, stamp: stamp))
                }
                try? await Task.sleep(for: .milliseconds(120))
            }
            for id in sites {
                let path = "/api/sites/\(id)"
                if let date = active?.date(path), date.timeIntervalSinceNow > -43_200 { continue }
                guard goesOn() else { return }
                _ = try? await Server.shared.data(path)
                try? await Task.sleep(for: .milliseconds(120))
            }
        }
    }

    // MARK: Voci già scritte

    func pastItems(_ list: [QuoteSummary]) -> [PastItem] {
        list.flatMap { quote -> [PastItem] in
            if let ready = items[quote.id] { return ready }
            guard let kept = quotes[quote.id] else { return [] }
            let new = PastItem.all(in: kept.draft ?? kept.saved, quote)
            items[quote.id] = new
            return new
        }
    }
}

/// I file cifrati, uno per risposta. Si scrive in fila, fuori dal filo principale.
final class LocalFiles: Sendable {
    static let quotePrefix = "quote-"

    private let folder: URL
    private let key: SymmetricKey
    private let queue = DispatchQueue(label: "dieffe.local-files", qos: .utility)

    init(name: String, key: SymmetricKey) {
        self.key = key
        folder = URL.applicationSupportDirectory.appending(path: "\(Bundle.main.bundleIdentifier ?? "it.dieffe.preventivi.mac")/\(name)", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    }

    private func file(_ name: String) -> URL { folder.appending(path: name.replacing("/", with: "_").replacing("?", with: "_")) }

    func write(_ data: Data, _ name: String) {
        queue.async { [self] in
            guard let sealed = try? AES.GCM.seal(data, using: key).combined else { return }
            try? sealed.write(to: file(name), options: .atomic)
        }
    }

    func read(_ name: String) -> Data? { queue.sync { open(file(name)) } }

    private func open(_ url: URL) -> Data? {
        guard let data = try? Data(contentsOf: url), let box = try? AES.GCM.SealedBox(combined: data) else { return nil }
        return try? AES.GCM.open(box, using: key)
    }

    func date(_ name: String) -> Date? {
        queue.sync { (try? FileManager.default.attributesOfItem(atPath: file(name).path))?[.modificationDate] as? Date }
    }

    func remove(_ name: String) { queue.async { [self] in try? FileManager.default.removeItem(at: file(name)) } }

    private func names() -> [URL] { (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [] }

    /// Solo i file che questa classe ha scritto, nella sua cartella.
    func wipe() { queue.sync { for url in names() { try? FileManager.default.removeItem(at: url) } } }

    func finish() { queue.sync {} }

    @concurrent
    nonisolated func quotes() async -> [String: Shelf.Kept] {
        queue.sync {
            var result: [String: Shelf.Kept] = [:]
            for url in names() where url.lastPathComponent.hasPrefix(Self.quotePrefix) {
                if let data = open(url), let kept = try? JSONDecoder().decode(Shelf.Kept.self, from: data) { result[kept.saved.id] = kept }
            }
            return result
        }
    }
}
