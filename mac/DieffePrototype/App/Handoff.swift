import Foundation

/// Il passaggio dalla vecchia app (electron/handoff.ts): quando qui si è dentro con i
/// dati veri si scrive un segno. Solo allora la vecchia app si chiude e va nel Cestino.
@MainActor
enum Handoff {
    private static let file = URL.applicationSupportDirectory
        .appending(path: "\(Bundle.main.bundleIdentifier ?? "it.dieffe.preventivi.mac")/pronta.json")

    static func signalIfReady() {
        guard Account.shared.state == .ready, Account.shared.isLive, !Connection.shared.isOffline else { return }
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        try? JSONEncoder().encode(["version": AppInfo.version, "at": Date.now.ISO8601Format()]).write(to: file, options: .atomic)
    }
}
