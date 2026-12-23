import AppKit
import CryptoKit
import Security
import SwiftUI

/// Aggiornamenti da soli, come faceva l'app Electron (electron/updates.ts): si scarica la
/// versione nuova da GitHub (etichette «mac-v…»), si controllano impronta e firma e si
/// installa alla chiusura, o subito con «Riavvia per aggiornare».
@MainActor @Observable
final class Updater {
    static let shared = Updater()

    enum State: Equatable { case idle, checking, upToDate, downloading(String), ready(String), failed(String) }

    private(set) var state = State.idle
    var readyVersion: String? { if case .ready(let version) = state { version } else { nil } }

    static let releasesPage = URL(string: "https://github.com/thomas-addamo/dieffe-preventivi/releases")!
    private static let every = Duration.seconds(6 * 60 * 60)

    @ObservationIgnored private var package: UpdatePackage?
    @ObservationIgnored private var reopens = false
    @ObservationIgnored private var isBusy = false

    /// Le app di prova hanno un altro nome interno: non si aggiornano.
    private var isEnabled: Bool {
        #if DEBUG
        UserDefaults.standard.string(forKey: "DieffeUpdateFeed") != nil
        #else
        Bundle.main.bundleIdentifier == "it.dieffe.preventivi.mac"
        #endif
    }

    private var feed: URL {
        #if DEBUG
        if let text = UserDefaults.standard.string(forKey: "DieffeUpdateFeed"), let url = URL(string: text) { return url }
        #endif
        return URL(string: "https://api.github.com/repos/thomas-addamo/dieffe-preventivi/releases?per_page=30")!
    }

    func start() {
        guard isEnabled else { return }
        Task {
            try? await Task.sleep(for: .seconds(8))
            while true {
                await check(quietly: true)
                try? await Task.sleep(for: Self.every)
            }
        }
    }

    /// `quietly`: il controllo da solo non mostra errori, si riprova più tardi.
    func check(quietly: Bool = false) async {
        guard isEnabled else { return state = .upToDate }
        guard !isBusy, readyVersion == nil else { return }
        isBusy = true
        defer { isBusy = false }
        if !quietly { state = .checking }
        do {
            guard let release = try await UpdatePackage.newest(from: feed, after: AppInfo.version) else { return state = .upToDate }
            state = .downloading(release.version)
            package = try await UpdatePackage.prepare(release)
            withAnimation(Motion.page) { state = .ready(release.version) }
        } catch {
            state = quietly ? .idle : .failed(error is URLError ? "Non riesco a collegarmi. Riprova tra poco." : error.localizedDescription)
        }
    }

    func restart() {
        guard package != nil else { return }
        reopens = true
        NSApp.terminate(nil)
    }

    /// Si è scelto di restare: alla prossima chiusura non si riapre da sola.
    func cancelRestart() { reopens = false }

    /// Ultimo atto alla chiusura: un aiutante aspetta che l'app sia chiusa e la sostituisce.
    func installOnQuit() {
        guard let package else { return }
        self.package = nil
        package.install(reopens: reopens)
    }
}

/// Una versione scaricata, controllata e pronta da mettere al posto di questa.
nonisolated struct UpdatePackage: Sendable {
    struct Release: Sendable { let version: String, url: URL, digest: String }

    struct Problem: LocalizedError {
        let errorDescription: String?
        init(_ text: String) { errorDescription = text }
    }

    let app: URL
    let folder: URL

    // MARK: Che cosa c'è di nuovo

    private struct Item: Decodable {
        struct Asset: Decodable { let name: String, digest: String?, browser_download_url: URL }
        let tag_name: String, draft: Bool, prerelease: Bool, assets: [Asset]
    }

    static func isNewer(_ a: String, than b: String) -> Bool { a.compare(b, options: .numeric) == .orderedDescending }

    static func newest(from feed: URL, after current: String) async throws -> Release? {
        var request = URLRequest(url: feed, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 30)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw Problem("GitHub non risponde. Riprova tra poco.") }
        var best: Release?
        for item in try JSONDecoder().decode([Item].self, from: data) where !item.draft && !item.prerelease {
            guard let tag = item.tag_name.wholeMatch(of: /mac-v(\d+\.\d+\.\d+)/) else { continue }
            let version = String(tag.1)
            // Senza impronta non si installa: non si potrebbe controllare.
            guard isNewer(version, than: best?.version ?? current), let asset = item.assets.first(where: { $0.name == "Dieffe-mac.zip" }),
                  let digest = asset.digest, digest.hasPrefix("sha256:") else { continue }
            best = Release(version: version, url: asset.browser_download_url, digest: String(digest.dropFirst(7)))
        }
        return best
    }

    // MARK: Scaricare e controllare

    @concurrent
    static func prepare(_ release: Release) async throws -> UpdatePackage {
        let target = Bundle.main.bundleURL
        guard !target.path.hasPrefix("/Volumes/"), !target.path.contains("/AppTranslocation/"),
              FileManager.default.isWritableFile(atPath: target.deletingLastPathComponent().path) else {
            throw Problem("Sposta Dieffe nella cartella Applicazioni, così può aggiornarsi da sola.")
        }
        let folder = FileManager.default.temporaryDirectory.appending(path: "dieffe-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        do {
            let (file, response) = try await URLSession.shared.download(from: release.url)
            defer { try? FileManager.default.removeItem(at: file) }
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw Problem("Non riesco a scaricare l'aggiornamento.") }
            guard try sha256(file) == release.digest else { throw Problem("L'aggiornamento scaricato non è integro.") }
            let unpacked = folder.appending(path: "app", directoryHint: .isDirectory)
            try run("/usr/bin/ditto", ["-x", "-k", file.path, unpacked.path])
            let app = unpacked.appending(path: "Dieffe.app", directoryHint: .isDirectory)
            try verify(app, version: release.version)
            return UpdatePackage(app: app, folder: folder)
        } catch {
            try? FileManager.default.removeItem(at: folder)
            throw error
        }
    }

    private static func sha256(_ file: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: file)
        defer { try? handle.close() }
        var hash = SHA256()
        while let part = try handle.read(upToCount: 1 << 20), !part.isEmpty { hash.update(data: part) }
        return hash.finalize().map { String(format: "%02x", $0) }.joined()
    }

    /// È davvero la nostra app, intera, della versione annunciata e adatta a questo Mac.
    private static func verify(_ app: URL, version: String) throws {
        var code: SecStaticCode?
        let flags = SecCSFlags(rawValue: kSecCSStrictValidate | kSecCSCheckAllArchitectures | kSecCSCheckNestedCode)
        guard SecStaticCodeCreateWithPath(app as CFURL, [], &code) == errSecSuccess, let code,
              SecStaticCodeCheckValidity(code, flags, nil) == errSecSuccess,
              let info = NSDictionary(contentsOf: app.appending(path: "Contents/Info.plist")),
              info["CFBundleIdentifier"] as? String == Bundle.main.bundleIdentifier,
              info["CFBundleShortVersionString"] as? String == version else { throw Problem("L'aggiornamento scaricato non è valido.") }
        let system = ProcessInfo.processInfo.operatingSystemVersion
        if let minimum = info["LSMinimumSystemVersion"] as? String,
           isNewer(minimum, than: "\(system.majorVersion).\(system.minorVersion).\(system.patchVersion)") {
            throw Problem("La versione \(version) richiede macOS \(minimum).")
        }
    }

    private static func run(_ tool: String, _ arguments: [String]) throws {
        let process = Process()
        process.executableURL = URL(filePath: tool)
        process.arguments = arguments
        try process.run()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { throw Problem("Non riesco ad aprire l'aggiornamento scaricato.") }
    }

    // MARK: Sostituire

    /// Se qualcosa va storto torna al suo posto la versione di prima.
    private static let script = """
    PID="$1"; NEW="$2"; TARGET="$3"; REOPEN="$4"; WORK="$5"
    for i in $(seq 1 600); do kill -0 "$PID" 2>/dev/null || break; sleep 0.1; done
    if ! kill -0 "$PID" 2>/dev/null; then
      BACKUP="$WORK/precedente.app"
      if mv "$TARGET" "$BACKUP"; then
        if /usr/bin/ditto "$NEW" "$TARGET" && /usr/bin/codesign --verify --deep --strict "$TARGET"; then
          :
        else
          rm -rf "$TARGET"; mv "$BACKUP" "$TARGET" || exit 1
        fi
      fi
      [ "$REOPEN" = "1" ] && /usr/bin/open "$TARGET"
    fi
    rm -rf "$WORK"
    """

    func install(reopens: Bool) {
        let process = Process()
        process.executableURL = URL(filePath: "/bin/bash")
        process.arguments = ["-c", Self.script, "dieffe-aggiorna", String(ProcessInfo.processInfo.processIdentifier),
                             app.path, Bundle.main.bundlePath, reopens ? "1" : "0", folder.path]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try? process.run()
    }
}

/// Accanto alla campanella, solo quando c'è una versione pronta.
struct UpdateButton: View {
    private let updater = Updater.shared

    var body: some View {
        if let version = updater.readyVersion {
            Button { updater.restart() } label: {
                Label("Aggiorna", systemImage: "arrow.down.circle.fill").labelStyle(.titleAndIcon)
            }
            .help("Dieffe \(version) è pronta: si riavvia e si aggiorna in pochi secondi. Oppure chiudi l'app quando vuoi, fa da sola.")
        }
    }
}

/// In Impostazioni › Informazioni.
struct UpdateStatusRow: View {
    private let updater = Updater.shared

    var body: some View {
        VStack(spacing: 8) {
            switch updater.state {
            case .idle: button("Controlla aggiornamenti")
            case .checking: waiting("Controllo…")
            case .downloading(let version): waiting("Scarico la versione \(version)…")
            case .upToDate:
                note("Hai l'ultima versione.")
                button("Controlla di nuovo")
            case .ready(let version):
                note("La versione \(version) è pronta. Si installa da sola quando chiudi l'app.")
                Button("Riavvia per aggiornare") { updater.restart() }.buttonStyle(.glassProminent)
            case .failed(let text):
                note(text)
                HStack {
                    button("Riprova")
                    Link("Scarica a mano", destination: Updater.releasesPage).buttonStyle(.glass)
                }
            }
        }
        .animation(Motion.page, value: updater.state)
    }

    private func button(_ title: String) -> some View {
        Button(title) { Task { await updater.check() } }.buttonStyle(.glass)
    }

    private func note(_ text: String) -> some View {
        Text(text).font(.df(.caption2)).foregroundStyle(.secondary).multilineTextAlignment(.center)
    }

    private func waiting(_ text: String) -> some View {
        HStack(spacing: 8) {
            ProgressView().controlSize(.small)
            note(text)
        }
    }
}
