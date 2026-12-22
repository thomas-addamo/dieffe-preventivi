import AppKit

/// Una notifica nella campanella: gli stessi campi della tabella `notifications`.
struct NotificationRecord: Identifiable, Hashable {
    var id = UUID().uuidString
    let userID: String
    let kind: NoticeKind
    let title: String
    var body = ""
    /// L'indirizzo da aprire, come sul server: «/preventivi/q3». Vuoto = niente da aprire.
    var link = ""
    var date = Date.now
    var isRead = false
}

extension DataStore {
    /// Le ultime 30, come oggi.
    var myNotifications: [NotificationRecord] {
        let user = viewedUserID ?? myUserID
        return Array(notifications.lazy.filter { $0.userID == user }.prefix(30))
    }

    var unreadCount: Int { myNotifications.count { !$0.isRead } }

    func markRead(_ id: NotificationRecord.ID) {
        guard let index = notifications.firstIndex(where: { $0.id == id }), !notifications[index].isRead else { return }
        notifications[index].isRead = true
        sendNotification("PATCH", "/\(id)")
    }

    func markAllRead() {
        let user = viewedUserID ?? myUserID
        var all = notifications
        for index in all.indices where all[index].userID == user { all[index].isRead = true }
        notifications = all
        sendNotification("PATCH", "")
    }

    /// Con i dati veri in sola lettura cambia solo qui: a bassa voce, senza avvisi.
    private func sendNotification(_ method: String, _ path: String) {
        guard isLive, !Server.shared.source.isReadOnly else { return }
        send { try await Server.shared.send(method, "/api/notifications" + path) }
    }

    func deleteNotification(_ id: NotificationRecord.ID) {
        notifications.removeAll { $0.id == id }
        sendNotification("DELETE", "/\(id)")
    }

    /// Il numero rosso sull'icona nel Dock.
    func showBadgeInDock() {
        let count = unreadCount
        NSApp?.dockTile.badgeLabel = count == 0 ? nil : count > 99 ? "99+" : "\(count)"
    }
}

enum SampleNotifications {
    private static func ago(_ hours: Double) -> Date { .now.addingTimeInterval(-hours * 3600) }

    static let all: [NotificationRecord] = [
        .init(userID: "u1", kind: .status, title: "P-2026-117 aperto dal cliente", body: "Condominio Le Querce ha aperto il preventivo dal link.",
              link: "/preventivi/q2", date: ago(0.6)),
        .init(userID: "u1", kind: .site, title: "Fase completata a Villa Ferri", body: "Davide ha segnato come finita la fase «Smontaggio vecchio impianto».",
              link: "/cantieri/\(DataStore.siteID(for: "q12"))", date: ago(3.2)),
        .init(userID: "u1", kind: .support, title: "Elena chiede una mano", body: "«Come faccio ad aggiungere un lavoro extra a un preventivo già accettato?»",
              date: ago(20)),
        .init(userID: "u1", kind: .signed, title: "P-2026-116 firmato", body: "Marco Rossi ha accettato e firmato il preventivo da 27.890,00 €.",
              link: "/preventivi/q3", date: ago(74), isRead: true),
        .init(userID: "u1", kind: .assigned, title: "Davide ha creato un lavoro extra", body: "P-2026-116-E1, punti luce aggiuntivi.",
              link: "/preventivi/q4", date: ago(26), isRead: true),
        .init(userID: "u1", kind: .rejected, title: "P-2026-113 rifiutato", body: "Studio Marini ha rifiutato il preventivo.",
              link: "/preventivi/q7", date: ago(265), isRead: true),
        .init(userID: "u1", kind: .deleted, title: "P-2026-106 nel cestino", body: "Spostato da Davide.", link: "/cestino", date: ago(264), isRead: true),
        .init(userID: "u1", kind: .maintenance, title: "Manutenzione completata", body: "Il listino è stato riordinato: 2 voci unite, 1 eliminata.",
              link: "/listino", date: ago(340), isRead: true),
        .init(userID: "u2", kind: .assigned, title: "Preventivo assegnato a te", body: "Thomas ti ha passato P-2026-099.", link: "/preventivi/q12", date: ago(5)),
    ].sorted { $0.date > $1.date }
}
