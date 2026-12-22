import CryptoKit
import Foundation
import Security

/// La sessione dell'utente (cookie `dieffe_session`) nel Portachiavi del Mac,
/// una per ogni origine dei dati.
enum SessionStore {
    struct Session: Codable {
        let token: String
        let expires: Date?
    }

    static func load(_ source: DataSource) -> Session? {
        var query = query(source)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess, let data = item as? Data,
              let session = try? JSONDecoder().decode(Session.self, from: data) else { return nil }
        if let expires = session.expires, expires < .now {
            clear(source)
            return nil
        }
        return session
    }

    static func save(_ session: Session, for source: DataSource) {
        guard let data = try? JSONEncoder().encode(session) else { return }
        let update = [kSecValueData as String: data]
        if SecItemUpdate(query(source) as CFDictionary, update as CFDictionary) == errSecItemNotFound {
            var add = query(source)
            add[kSecValueData as String] = data
            add[kSecAttrLabel as String] = "Dieffe Preventivi"
            SecItemAdd(add as CFDictionary, nil)
        }
    }

    static func clear(_ source: DataSource) { SecItemDelete(query(source) as CFDictionary) }

    /// La chiave della copia dei dati su questo Mac (`Shelf`): si crea la prima volta.
    static func localKey(_ source: DataSource) -> SymmetricKey? {
        var item = query(source)
        item[kSecAttrAccount as String] = "\(source.rawValue).copia"
        var search = item
        search[kSecReturnData as String] = true
        var found: CFTypeRef?
        let status = SecItemCopyMatching(search as CFDictionary, &found)
        if status == errSecSuccess, let data = found as? Data { return SymmetricKey(data: data) }
        // Se il Portachiavi non risponde si fa senza copia: non si butta quella che c'è.
        guard status == errSecItemNotFound else { return nil }
        let key = SymmetricKey(size: .bits256)
        item[kSecValueData as String] = key.withUnsafeBytes { Data($0) }
        item[kSecAttrLabel as String] = "Dieffe, copia dei dati"
        return SecItemAdd(item as CFDictionary, nil) == errSecSuccess ? key : nil
    }

    private static func query(_ source: DataSource) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: "\(Bundle.main.bundleIdentifier ?? "it.dieffe.preventivi.mac").session",
         kSecAttrAccount as String: source.rawValue]
    }
}
