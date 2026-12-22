import SwiftUI

// Amministrazione: utenti, sessioni, registro e notifiche, con le regole del
// server (`/api/users`, `/api/admin/*`).

enum UserRole: String, CaseIterable, Identifiable {
    case admin, editor, viewer

    var id: String { rawValue }

    var label: String {
        switch self {
        case .admin: "Amministratore"
        case .editor: "Editor"
        case .viewer: "Visualizzatore"
        }
    }

    var detail: String {
        switch self {
        case .admin: "Gestisce utenti e impostazioni, accesso completo a tutti i preventivi"
        case .editor: "Crea e modifica preventivi, clienti e comunicazioni"
        case .viewer: "Vede i preventivi e li scarica in PDF, senza modificarli"
        }
    }

    var symbol: String {
        switch self {
        case .admin: "shield"
        case .editor: "pencil"
        case .viewer: "eye"
        }
    }

    var color: Color {
        switch self {
        case .admin: Theme.accentInk
        case .editor: .adaptive(light: 0x15803D, dark: 0x4ADE80)
        case .viewer: .secondary
        }
    }
}

struct UserRecord: Identifiable, Hashable {
    let id: String
    var name: String
    var email: String
    var role: UserRole
    var isDisabled = false
    var createdAt = Date.now
    var lastLogin: Date?

    var firstName: String { name.components(separatedBy: " ").first ?? name }
    var initials: String { name.split(separator: " ").prefix(2).compactMap(\.first).map(String.init).joined().uppercased() }

    func matches(_ search: String) -> Bool {
        let text = search.trimmingCharacters(in: .whitespaces)
        return text.isEmpty || [name, email, role.label].contains { $0.localizedStandardContains(text) }
    }
}

/// Da dove si entra. Nell'app vera si ricava dallo «user agent».
enum Device: String {
    case mac = "App per Mac", windows = "App per Windows", iphone = "App per iPhone", safari = "Safari", chrome = "Chrome", edge = "Edge", other = "Browser"

    var symbol: String {
        switch self {
        case .mac, .windows: "laptopcomputer"
        case .iphone: "iphone"
        default: "globe"
        }
    }
}

struct AccessEntry: Identifiable {
    let id = UUID()
    let date: Date
    let ip: String
    let device: Device
    var succeeded = true
}

struct SessionRecord: Identifiable, Hashable {
    let id: String
    let userID: String
    let device: Device
    let ip: String
    let createdAt: Date
    let expiresAt: Date
    /// «Visualizza come»: aperta da un amministratore al posto dell'utente.
    var isImpersonated = false
}

// MARK: - Registro

struct AuditRecord: Identifiable, Hashable {
    struct Change: Hashable {
        let name: String, value: String
    }

    let id: String
    let date: Date
    /// Il nome tecnico sul server, per esempio `quote.locked`.
    let action: String
    let userID: String?
    /// Di cosa si parla: codice del preventivo, cantiere, utente.
    let subject: String
    let entityID: String
    var changes: [Change] = []

    var kind: Kind { Self.kinds[action] ?? Kind(label: action, symbol: "circle", color: .secondary) }

    struct Kind {
        let label: String, symbol: String, color: Color
    }

    static let kinds: [String: Kind] = [
        "quote.deleted": .init(label: "Preventivo eliminato", symbol: "trash", color: .red),
        "quote.restored": .init(label: "Preventivo ripristinato", symbol: "arrow.uturn.backward", color: .green),
        "quote.permanently_deleted": .init(label: "Preventivo eliminato definitivamente", symbol: "trash.slash", color: .red),
        "quote.signature_revoked": .init(label: "Firma annullata", symbol: "signature", color: .orange),
        "quote.reassigned": .init(label: "Preventivo riassegnato", symbol: "person.2", color: .blue),
        "quote.locked": .init(label: "Preventivo bloccato", symbol: "lock", color: .orange),
        "quote.unlocked": .init(label: "Preventivo sbloccato", symbol: "lock.open", color: .orange),
        "quote.unlock_requested": .init(label: "Sblocco richiesto", symbol: "lock.rotation", color: .orange),
        "quote.unlock_rejected": .init(label: "Sblocco rifiutato", symbol: "lock.slash", color: .red),
        "quote.duplicated": .init(label: "Preventivo duplicato", symbol: "plus.square.on.square", color: .blue),
        "quote.emailed": .init(label: "Preventivo inviato per email", symbol: "paperplane", color: .blue),
        "quote.extra_created": .init(label: "Lavoro extra creato", symbol: "doc.badge.plus", color: .orange),
        "quote.voice_command": .init(label: "Comando vocale", symbol: "waveform", color: .purple),
        "site_completed": .init(label: "Lavori conclusi (cantiere archiviato)", symbol: "checkmark.seal", color: .green),
        "site_reopened": .init(label: "Cantiere riaperto", symbol: "hammer", color: .blue),
        "site_deleted": .init(label: "Cantiere eliminato definitivamente", symbol: "trash.slash", color: .red),
        "price_list.maintenance": .init(label: "Riordino del listino", symbol: "wand.and.stars", color: .purple),
        "user.password_reset": .init(label: "Password reimpostata", symbol: "key", color: .orange),
        "user.password_changed": .init(label: "Password cambiata", symbol: "key", color: .blue),
    ]
}

// MARK: - Notifiche

/// I tipi di `notification-meta.ts`: i primi quattro si inviano a mano, gli altri li crea il server.
enum NoticeKind: String {
    case feature, announcement, maintenance, alert
    case signed, rejected, status, assigned, locked, unlocked, deleted, support, site, system

    static let sendable: [NoticeKind] = [.feature, .announcement, .maintenance, .alert]

    var label: String {
        switch self {
        case .feature: "Nuova funzionalità"
        case .announcement: "Comunicazione"
        case .maintenance: "Manutenzione"
        case .alert: "Avviso importante"
        case .signed: "Preventivo firmato"
        case .rejected: "Preventivo rifiutato"
        case .status: "Stato preventivo"
        case .assigned: "Preventivo assegnato"
        case .locked: "Preventivo bloccato"
        case .unlocked: "Preventivo sbloccato"
        case .deleted: "Preventivo nel cestino"
        case .support: "Richiesta d'aiuto"
        case .site: "Cantiere"
        case .system: "Sistema"
        }
    }

    var detail: String {
        switch self {
        case .feature: "Annuncia una novità dell'app."
        case .announcement: "Un avviso generale a tutto il team."
        case .maintenance: "Un'interruzione programmata."
        case .alert: "Urgente, da leggere subito."
        default: ""
        }
    }

    var symbol: String {
        switch self {
        case .feature: "sparkles"
        case .announcement: "megaphone"
        case .maintenance: "wrench.and.screwdriver"
        case .alert: "exclamationmark.triangle"
        case .signed: "signature"
        case .rejected: "xmark.circle"
        case .status: "arrow.triangle.2.circlepath"
        case .assigned: "person.badge.plus"
        case .locked: "lock"
        case .unlocked: "lock.open"
        case .deleted: "trash"
        case .support: "lifepreserver"
        case .site: "hammer"
        case .system: "info.circle"
        }
    }

    var color: Color {
        switch self {
        case .feature, .assigned: .adaptive(light: 0x7C3AED, dark: 0xC4B5FD)
        case .announcement, .status: .adaptive(light: 0x2563EB, dark: 0x60A5FA)
        case .maintenance, .locked, .unlocked: .adaptive(light: 0xB45309, dark: 0xFBBF24)
        case .alert, .rejected: .adaptive(light: 0xDC2626, dark: 0xF87171)
        case .signed: .adaptive(light: 0x047857, dark: 0x34D399)
        case .support: .adaptive(light: 0x0369A1, dark: 0x38BDF8)
        case .site: .adaptive(light: 0xC2410C, dark: 0xFB923C)
        case .deleted, .system: .secondary
        }
    }
}

struct NoticeDraft: Equatable {
    static let titleLimit = 120, bodyLimit = 500
    /// Le pagine dell'app che una notifica può aprire, con il loro indirizzo sul server.
    static let pages: [(name: String, path: String)] = [
        ("Home", "/dashboard"), ("Preventivi", "/preventivi"), ("Lavori extra", "/lavori-extra"), ("Clienti", "/clienti"),
        ("Cantieri", "/cantieri"), ("Listino", "/listino"), ("Comunicazioni", "/comunicazioni"),
    ]

    var kind = NoticeKind.feature
    var title = ""
    var body = ""
    var link = ""
    /// Un indirizzo scritto a mano, per esempio quello di un preventivo.
    var hasOtherLink = false
    /// nil = tutti.
    var userID: String?

    var cleanTitle: String { title.trimmingCharacters(in: .whitespacesAndNewlines) }
    var cleanBody: String { body.trimmingCharacters(in: .whitespacesAndNewlines) }
    var cleanLink: String { link.trimmingCharacters(in: .whitespaces) }
}

// MARK: - Password

/// Le regole di `password-policy.ts`.
enum PasswordRules {
    static func error(_ text: String) -> String? {
        if text.count < 8 { return "Almeno 8 caratteri" }
        if text.count > 128 { return "Massimo 128 caratteri" }
        if text.firstMatch(of: /[a-zA-Z]/) == nil { return "Almeno una lettera" }
        if text.firstMatch(of: /[0-9]/) == nil { return "Almeno un numero" }
        return nil
    }

    /// Da 1 (debole) a 4 (forte).
    static func strength(_ text: String) -> (score: Int, label: String, color: Color) {
        var points = [8, 12, 16].filter { text.count >= $0 }.count
        if text.contains(/[a-z]/), text.contains(/[A-Z]/) { points += 1 }
        if text.contains(/[0-9]/) { points += 1 }
        if text.contains(/[^a-zA-Z0-9]/) { points += 1 }
        if Set(text).count == 1, text.count > 1 { points -= 2 }
        if text.lowercased().prefixMatch(of: /0123|1234|2345|3456|4567|5678|6789|abcd|qwer|password|admin/) != nil { points -= 2 }
        return switch points {
        case ...1: (1, "Debole", .red)
        case 2: (2, "Sufficiente", .orange)
        case 3, 4: (3, "Buona", .blue)
        default: (4, "Forte", .green)
        }
    }

    /// Senza caratteri che si confondono (0/O, 1/l/I), con almeno uno per tipo.
    static func generate() -> String {
        let sets = ["abcdefghijkmnpqrstuvwxyz", "ABCDEFGHJKLMNPQRSTUVWXYZ", "23456789", "!@#$%&*?-_+="]
        let all = Array(sets.joined())
        let picks = sets.map { $0.randomElement()! } + (0..<12).map { _ in all.randomElement()! }
        return String(picks.shuffled())
    }
}

// MARK: - Azioni

extension DataStore {
    static var myUserID: String { shared.myUserID }
    static var mySessionID: String { shared.mySessionID }

    var me: UserRecord { user(myUserID) ?? UserRecord(id: myUserID, name: "", email: "", role: .viewer) }
    var activeUsers: [UserRecord] { users.filter { !$0.isDisabled }.sorted { $0.name.localizedCompare($1.name) == .orderedAscending } }

    func user(_ id: String?) -> UserRecord? { users.first { $0.id == id } }

    /// Chi ha creato preventivi non si può eliminare: il server non può lasciarli senza autore.
    func quoteCount(of user: UserRecord) -> Int {
        (quotes + trash.map(\.quote)).filter { $0.authorName == user.firstName }.count
    }

    func isEmailTaken(_ email: String) -> Bool { users.contains { $0.email.lowercased() == email.lowercased() } }

    func createUser(_ user: UserRecord, password: String) async throws -> UserRecord {
        guard allowsWriting() else { throw CancellationError() }
        var user = user
        if isLive {
            let id = try await Server.shared.send("POST", "/api/users", ["name": user.name, "email": user.email, "password": password, "role": user.role.rawValue],
                                                  as: Wire.ID.self).id
            user = UserRecord(id: id, name: user.name, email: user.email, role: user.role)
        }
        users.insert(user, at: 0)
        return user
    }

    /// Aggiorna un utente. Disattivarlo o cambiargli la password lo fa uscire da tutti i dispositivi.
    func update(_ user: UserRecord, password: String? = nil) {
        guard allowsWriting(), let index = users.firstIndex(where: { $0.id == user.id }) else { return }
        let old = users[index]
        users[index] = user
        if user.isDisabled || password != nil { sessions.removeAll { $0.userID == user.id && $0.id != mySessionID } }
        if password != nil, !isLive {
            audit.insert(AuditRecord(id: newID(), date: .now, action: "user.password_reset", userID: myUserID, subject: user.name, entityID: user.id,
                                     changes: [.init(name: "Da un amministratore", value: "Sì"), .init(name: "Da cambiare all'accesso", value: "Sì")]), at: 0)
        }
        var json: JSON = [:]
        if user.name != old.name { json["name"] = user.name }
        if user.role != old.role { json["role"] = user.role.rawValue }
        if user.isDisabled != old.isDisabled { json["disabled"] = user.isDisabled }
        if let password { json["password"] = password }
        guard !json.isEmpty else { return }
        send { try await Server.shared.send("PATCH", "/api/users/\(user.id)", json) }
    }

    func deleteUser(_ id: String) {
        guard allowsWriting() else { return }
        users.removeAll { $0.id == id }
        sessions.removeAll { $0.userID == id }
        send { try await Server.shared.send("DELETE", "/api/users/\(id)") }
    }

    func endSession(_ id: String) {
        guard allowsWriting() else { return }
        sessions.removeAll { $0.id == id }
        send { try await Server.shared.send("DELETE", "/api/admin/sessions/\(id)") }
    }

    func accesses(of user: UserRecord) async throws -> [AccessEntry] {
        guard isLive else { return SampleAdmin.accesses(of: user) }
        return try await Server.shared.get("/api/admin/users/\(user.id)/access-log", as: [Wire.Access].self).map(\.entry)
    }

    /// «Visualizza come» nella dimostrazione: una sessione di 4 ore al posto dell'utente.
    fileprivate func startViewing(as user: UserRecord) {
        viewedUserID = user.id
        sessions.insert(SessionRecord(id: "come", userID: user.id, device: .mac, ip: SampleAdmin.officeIP, createdAt: .now,
                                      expiresAt: .now.addingTimeInterval(4 * 3600), isImpersonated: true), at: 0)
    }

    fileprivate func stopViewing() {
        viewedUserID = nil
        sessions.removeAll { $0.id == "come" }
    }
}

extension AppModel {
    /// Con il server è un accesso vero al suo posto: l'app riparte con i suoi dati.
    func startViewing(as user: UserRecord) {
        guard !store.isLive else {
            guard store.allowsWriting() else { return }
            return Account.shared.switchUser(to: user)
        }
        store.startViewing(as: user)
        searchText = ""
        select(.home)
    }

    /// Parte la notifica: arriva nella campanella di ognuno e, se è anche per me, compare subito.
    func sendNotice() {
        guard store.allowsWriting() else { return }
        let sent = notice
        notice = NoticeDraft()
        if store.isLive {
            store.send { [store] in
                try await Server.shared.send("POST", "/api/admin/notifications",
                                             ["type": sent.kind.rawValue, "title": sent.cleanTitle, "body": sent.cleanBody.trimmed, "link": sent.cleanLink.trimmed,
                                              "target": sent.userID ?? "all"])
                Task { await store.loadNotifications() }
            }
        } else {
            for user in store.activeUsers where sent.userID == nil || sent.userID == user.id {
                store.notifications.insert(NotificationRecord(userID: user.id, kind: sent.kind, title: sent.cleanTitle, body: sent.cleanBody,
                                                              link: sent.cleanLink), at: 0)
            }
        }
        if sent.userID == nil || sent.userID == currentUser.id { incomingNotice = sent }
    }

    /// Apre la pagina di un indirizzo del server («/listino», «/preventivi/q3», «/cantieri/…»).
    func openPage(_ path: String) {
        let parts = path.split(separator: "/").map(String.init)
        if parts.count == 2, parts[0] == "preventivi", quote(parts[1]) != nil { return openQuote(parts[1]) }
        if parts.count == 2, parts[0] == "cantieri", store.siteEntry(parts[1]) != nil { return openSite(parts[1]) }
        guard let section = AppSection.allCases.first(where: { $0.path == parts.first }), section.group != .admin || isAdmin else { return }
        select(section)
    }

    func startNewUser() {
        select(.utenti)
        showNewUser = true
    }

    func stopViewing() {
        guard !store.isLive else { return Account.shared.switchUser(to: nil) }
        store.stopViewing()
        select(.utenti)
    }
}

extension Format {
    /// «22 dic 2026, 18:09»
    static func moment(_ date: Date) -> String {
        date.formatted(.dateTime.day().month(.abbreviated).year().hour().minute().locale(Locale(identifier: "it_IT")))
    }
}

// MARK: - Dati finti

enum SampleAdmin {
    static let officeIP = "203.0.113.24"

    private static func ago(_ days: Double) -> Date { .now.addingTimeInterval(-days * 86_400) }

    static let users: [UserRecord] = [
        .init(id: "u1", name: "Thomas Addamo", email: "thomas@esempio.it", role: .admin, createdAt: ago(700), lastLogin: ago(0.02)),
        .init(id: "u2", name: "Davide Ferrero", email: "davide@esempio.it", role: .editor, createdAt: ago(640), lastLogin: ago(0.3)),
        .init(id: "u3", name: "Elena Sala", email: "elena@esempio.it", role: .editor, createdAt: ago(210), lastLogin: ago(1.2)),
        .init(id: "u4", name: "Paolo Neri", email: "paolo@esempio.it", role: .viewer, createdAt: ago(96), lastLogin: ago(6.1)),
        .init(id: "u5", name: "Sara Conti", email: "sara@esempio.it", role: .viewer, isDisabled: true, createdAt: ago(420), lastLogin: ago(88)),
    ]

    static let sessions: [SessionRecord] = [
        session("s1", "u1", .mac, officeIP, 0.02), session("s2", "u1", .iphone, "198.51.100.7", 3.4),
        session("s3", "u2", .mac, officeIP, 0.3), session("s4", "u2", .iphone, "198.51.100.61", 9.1),
        session("s5", "u3", .edge, officeIP, 1.2), session("s6", "u4", .safari, "192.0.2.118", 6.1),
        // Rimasta aperta da un altro dispositivo: scade da sola dopo 4 ore.
        .init(id: "s7", userID: "u3", device: .chrome, ip: "198.51.100.7", createdAt: ago(0.08), expiresAt: ago(0.08 - 4.0 / 24), isImpersonated: true),
    ]

    private static func session(_ id: String, _ user: String, _ device: Device, _ ip: String, _ days: Double) -> SessionRecord {
        .init(id: id, userID: user, device: device, ip: ip, createdAt: ago(days), expiresAt: ago(days - 30))
    }

    static func accesses(of user: UserRecord) -> [AccessEntry] {
        guard let last = user.lastLogin else { return [] }
        let devices: [Device] = user.role == .viewer ? [.safari, .iphone] : [.mac, .iphone, .mac, .chrome]
        return (0..<9).map { index in
            AccessEntry(date: last.addingTimeInterval(-Double(index * index) * 41_000 - Double(index) * 9_700),
                        ip: index % 3 == 1 ? "198.51.100.\(index * 7)" : officeIP, device: devices[index % devices.count], succeeded: index != 3)
        }
    }

    static let audit: [AuditRecord] = {
        func change(_ name: String, _ value: String) -> AuditRecord.Change { .init(name: name, value: value) }
        let events: [(Double, String, String?, String, [AuditRecord.Change])] = [
            (0.1, "quote.locked", "u1", "P-2026-117", [change("Motivo", "Firma del cliente in arrivo")]),
            (0.4, "price_list.maintenance", nil, "Listino", [change("Eliminate", "1"), change("Unite", "2"), change("Catalogate", "3")]),
            (0.6, "quote.extra_created", "u2", "P-2026-116-E2", [change("Preventivo", "P-2026-116")]),
            (1.1, "quote.voice_command", "u2", "P-2026-116", [change("Comando", "Aggiungi due punti luce in cucina")]),
            (2.0, "quote.deleted", "u1", "P-2026-109", [change("Titolo", "Rifacimento tetto e coibentazione")]),
            (2.0, "quote.deleted", "u1", "P-2026-109-E1", [change("Titolo", "Extra: lucernari e scala retrattile")]),
            (2.3, "quote.emailed", "u1", "P-2026-117", [change("Destinatario", "Condominio Le Querce")]),
            (4.2, "user.password_reset", "u1", "Paolo Neri", [change("Da un amministratore", "Sì"), change("Da cambiare all'accesso", "Sì")]),
            (4.1, "user.password_changed", "u4", "Paolo Neri", []),
            (6.5, "site_completed", "u1", "Trilocale Moretti", [change("Cantiere", "P-2026-104")]),
            (7.2, "quote.unlock_requested", "u3", "P-2026-115", [change("Messaggio", "Devo correggere le misure dei serramenti")]),
            (7.1, "quote.unlocked", "u1", "P-2026-115", []),
            (8.8, "quote.duplicated", "u2", "P-2026-110", [change("Copiato da", "P-2026-090")]),
            (11.0, "quote.deleted", "u2", "P-2026-106", [change("Titolo", "Controsoffitto e faretti negozio")]),
            (13.4, "quote.signature_revoked", "u1", "P-2026-112", [change("Firmato da", "Famiglia Bianchi")]),
            (17.6, "quote.reassigned", "u1", "P-2026-099", [change("Da", "Thomas Addamo"), change("A", "Davide Ferrero")]),
            (21.3, "site_reopened", "u2", "Villa Ferri", [change("Cantiere", "P-2026-099")]),
            (25.0, "quote.deleted", "u2", "P-2026-101", [change("Titolo", "Prova preventivo bagno (doppione)")]),
            (31.7, "quote.restored", "u1", "P-2026-095", []),
            (33.2, "quote.permanently_deleted", "u1", "P-2026-088", [change("Titolo", "Bozza vuota")]),
            (47.9, "site_deleted", "u1", "Magazzino di prova", [change("Foto eliminate", "4")]),
        ]
        // Il riordino del listino passa ogni notte: riempie il registro come succede davvero.
        let nights = (1..<30).map { day in
            (Double(day) + 0.4, "price_list.maintenance", String?.none, "Listino", [change("Eliminate", "\(day % 3)"), change("Unite", "\(day % 2)")])
        }
        return (events + nights).sorted { $0.0 < $1.0 }.enumerated().map { index, event in
            AuditRecord(id: "a\(index)", date: ago(event.0), action: event.1, userID: event.2, subject: event.3,
                        entityID: "ev\(String(index * 7919 + 100_003, radix: 36))", changes: event.4)
        }
    }()
}
