import CryptoKit
import Foundation

/// La sessione dell'utente (cookie `dieffe_session`) e la chiave della copia dei dati,
/// una per ogni origine, in un file che solo questo utente del Mac può leggere.
///
/// Non nel Portachiavi: l'app non ha un certificato Apple (DF-032), quindi per il Mac
/// ogni aggiornamento è un'app diversa e chiederebbe la password ogni volta. È quello
/// che faceva l'app Electron.
enum SessionStore {
    struct Session: Codable {
        let token: String
        let expires: Date?
    }

    static func load(_ source: DataSource) -> Session? {
        guard let data = value(source.rawValue), let session = try? JSONDecoder().decode(Session.self, from: data) else { return nil }
        if let expires = session.expires, expires < .now {
            clear(source)
            return nil
        }
        return session
    }

    static func save(_ session: Session, for source: DataSource) {
        guard let data = try? JSONEncoder().encode(session) else { return }
        _ = set(data, source.rawValue)
    }

    static func clear(_ source: DataSource) { _ = set(nil, source.rawValue) }

    /// La chiave della copia dei dati su questo Mac (`Shelf`): si crea la prima volta.
    static func localKey(_ source: DataSource) -> SymmetricKey? {
        let name = "\(source.rawValue).copia"
        if let data = value(name) { return SymmetricKey(data: data) }
        // Se il file c'è ma non si legge si fa senza copia: non si butta quella che c'è.
        guard read() != nil else { return nil }
        let key = SymmetricKey(size: .bits256)
        return set(key.withUnsafeBytes { Data($0) }, name) ? key : nil
    }

    // MARK: Il file

    private static let folder = URL.applicationSupportDirectory
        .appending(path: Bundle.main.bundleIdentifier ?? "it.dieffe.preventivi.mac", directoryHint: .isDirectory)
    private static let file = folder.appending(path: "accesso.plist")

    /// Vuoto se il file non c'è ancora, `nil` se c'è ma non si riesce a leggere.
    private static func read() -> [String: Data]? {
        guard FileManager.default.fileExists(atPath: file.path) else { return [:] }
        guard let data = try? Data(contentsOf: file) else { return nil }
        return try? PropertyListDecoder().decode([String: Data].self, from: data)
    }

    private static func value(_ name: String) -> Data? {
        read()?[name]
    }

    private static func set(_ data: Data?, _ name: String) -> Bool {
        guard var values = read() else { return false }
        values[name] = data
        do {
            let manager = FileManager.default
            try manager.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
            // Il file nasce già privato, poi prende il posto dell'altro.
            let new = folder.appending(path: ".accesso-\(UUID().uuidString)")
            guard manager.createFile(atPath: new.path, contents: try PropertyListEncoder().encode(values), attributes: [.posixPermissions: 0o600]) else { return false }
            guard rename(new.path, file.path) == 0 else {
                try? manager.removeItem(at: new)
                return false
            }
            return true
        } catch {
            return false
        }
    }
}
