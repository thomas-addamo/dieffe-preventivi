import Foundation

enum ServerError: LocalizedError, Equatable {
    case unauthorized
    case readOnly
    case offline(DataSource)
    /// È caduta la connessione mentre il server lavorava: può averlo fatto o no.
    case interrupted
    case message(String, status: Int)

    var errorDescription: String? {
        switch self {
        case .unauthorized: "Sessione scaduta: accedi di nuovo."
        case .readOnly: "Con i dati veri per ora si può solo guardare. Per provare a modificare usa la copia di prova."
        case .offline(.copy): "La copia di prova è spenta: chiedi a Claude di riaccenderla."
        case .offline: "Sei senza connessione: per questo serve il server. Riprova quando torna."
        case .interrupted: "La connessione è caduta a metà: controlla com'è andata prima di rifarlo."
        case .message(let text, _): text
        }
    }
}

extension ServerError {
    /// Non dipende da quello che si è chiesto: il server non c'è o non sta bene.
    var isServerDown: Bool {
        switch self {
        case .offline, .interrupted: true
        case .message(_, let status): status >= 500
        default: false
        }
    }
}

typealias JSON = [String: Any?]

/// Le chiamate alle API del sito, le stesse dell'app iPhone (`APIClient.swift`).
@MainActor
final class Server {
    static let shared = Server()

    var source = DataSource.saved
    /// Il server ha risposto che la sessione non vale più.
    var onUnauthorized: (() -> Void)?
    /// La sessione in uso, in memoria: il Portachiavi si legge una volta sola.
    private(set) var session: SessionStore.Session?
    /// «Visualizza come»: la sessione dell'amministratore, per tornare indietro.
    private var adminToken: String?
    var isViewingAs: Bool { adminToken != nil }
    /// Si sta aprendo l'app senza connessione: le letture arrivano dalla copia sul Mac.
    var readsShelf = false
    /// All'apertura, se c'è una copia da mostrare, non si aspetta troppo.
    var patience: TimeInterval = 30

    private let network: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.httpShouldSetCookies = false
        config.httpCookieAcceptPolicy = .never
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.timeoutIntervalForRequest = 30
        return URLSession(configuration: config)
    }()

    // MARK: Sessione

    func restoreSession() -> Bool {
        #if DEBUG
        // Solo nelle build di prova: la sessione di un utente inventato sulla copia.
        if source == .copy, let token = ProcessInfo.processInfo.environment["DIEFFE_TEST_SESSION"] {
            session = .init(token: token, expires: nil)
            return true
        }
        #endif
        session = SessionStore.load(source)
        return session != nil
    }

    func forgetSession() {
        session = nil
        adminToken = nil
        SessionStore.clear(source)
    }

    /// Torna `true` se la password va cambiata subito.
    func login(email: String, password: String) async throws -> Bool {
        struct Reply: Decodable { let mustChangePassword: Bool? }
        let request = try request("POST", "/api/auth/login", json: ["email": email, "password": password])
        let (data, response) = try await load(request)
        guard response.statusCode == 200 else { throw Self.error(data, response.statusCode) }
        guard take(response), session != nil else { throw ServerError.message("Il server non ha aperto la sessione.", status: 200) }
        return (try? JSONDecoder().decode(Reply.self, from: data))?.mustChangePassword ?? false
    }

    func logout() async {
        _ = try? await send("POST", "/api/auth/logout")
        forgetSession()
    }

    /// «Visualizza come»: il server scambia la sessione con quella dell'utente.
    func impersonate(_ userID: String) async throws {
        let mine = session?.token
        _ = try await send("POST", "/api/admin/impersonate", ["userId": userID])
        adminToken = mine
    }

    func stopImpersonating() async throws {
        _ = try await send("POST", "/api/admin/stop-impersonate")
        if let adminToken { session = .init(token: adminToken, expires: session?.expires) }
        adminToken = nil
    }

    /// Prende i cookie della risposta. La sessione di «Visualizza come» resta in memoria.
    @discardableResult
    private func take(_ response: HTTPURLResponse) -> Bool {
        let headers = response.allHeaderFields.reduce(into: [String: String]()) { result, pair in
            if let key = pair.key as? String, let value = pair.value as? String { result[key] = value }
        }
        let cookies = HTTPCookie.cookies(withResponseHeaderFields: headers, for: source.baseURL)
        guard let cookie = cookies.first(where: { $0.name == "dieffe_session" && !$0.value.isEmpty }) else { return false }
        let viewing = cookies.contains { $0.name == "dieffe_admin_token" && !$0.value.isEmpty }
        let new = SessionStore.Session(token: cookie.value, expires: cookie.expiresDate)
        session = new
        if !viewing, adminToken == nil { SessionStore.save(new, for: source) }
        return true
    }

    // MARK: Richieste

    func get<T: Decodable & Sendable>(_ path: String, as type: T.Type = T.self) async throws -> T {
        try await Self.decode(try await data(path))
    }

    /// La risposta così com'è, senza una forma fissa.
    func data(_ path: String) async throws -> Data {
        if readsShelf {
            guard let kept = Shelf.shared.recall(path) else { throw ServerError.offline(source) }
            return kept
        }
        let data = try await perform(request("GET", path))
        Shelf.shared.remember(data, for: path)
        return data
    }

    /// Il server risponde? Basta una risposta qualsiasi, anche «non sei entrato».
    func answers() async -> Bool {
        var request = request("GET", "/api/notifications?limit=1")
        request.timeoutInterval = 8
        guard let (_, response) = try? await network.data(for: request) as? (Data, HTTPURLResponse) else { return false }
        return !Self.isDown(response.statusCode)
    }

    private static func isDown(_ status: Int) -> Bool { (502...504).contains(status) }

    @discardableResult
    func send(_ method: String, _ path: String, _ json: JSON = [:]) async throws -> Data {
        try await perform(request(method, path, json: json))
    }

    func send<T: Decodable & Sendable>(_ method: String, _ path: String, _ json: JSON = [:], as type: T.Type = T.self) async throws -> T {
        try await Self.decode(try await send(method, path, json))
    }

    /// Risposta senza una forma fissa (testo delle lettere, analisi di un file).
    func object(_ method: String, _ path: String, _ json: JSON = [:]) async throws -> [String: Any] {
        let data = try await perform(method == "GET" ? request(method, path) : request(method, path, json: json))
        return try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
    }

    /// Un elenco al posto dell'oggetto (riordino di sezioni e voci).
    func send(_ method: String, _ path: String, list: [JSON]) async throws {
        var request = request(method, path)
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: list.map(Self.plain))
        _ = try await perform(request)
    }

    /// Invia un file (campo «file» più eventuali campi di testo).
    func upload(_ path: String, _ file: Data, name: String, type: String, fields: [String: String] = [:]) async throws -> Data {
        let form = MultipartForm(fields: fields, file: file, name: name, type: type)
        var request = request("POST", path)
        request.setValue(form.contentType, forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 90
        request.httpBody = form.body
        return try await perform(request)
    }

    /// Scarica un documento (PDF, Excel…) in una cartella temporanea, col nome dato dal server.
    func download(_ path: String) async throws -> URL {
        var request = request("GET", path)
        request.setValue("*/*", forHTTPHeaderField: "Accept")
        request.timeoutInterval = 90
        let (data, response) = try await respond(request)
        let folder = FileManager.default.temporaryDirectory.appending(path: "Dieffe/\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let name = (response.suggestedFilename ?? "documento.pdf").replacing("/", with: "-")
        let file = folder.appending(path: name)
        try data.write(to: file)
        return file
    }

    // MARK: Interni

    private func request(_ method: String, _ path: String) -> URLRequest {
        var request = URLRequest(url: URL(string: path, relativeTo: source.baseURL)!)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue(AppInfo.userAgent, forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = patience
        return request
    }

    private func request(_ method: String, _ path: String, json: JSON) throws -> URLRequest {
        var request = request(method, path)
        guard method != "GET", !(method == "DELETE" && json.isEmpty) else { return request }
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: Self.plain(json))
        if path.hasPrefix("/api/ai/") { request.timeoutInterval = 60 }
        return request
    }

    private static func plain(_ json: JSON) -> [String: Any] { json.mapValues { $0 ?? NSNull() } }

    private func perform(_ request: URLRequest) async throws -> Data { try await respond(request).0 }

    private func respond(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        var refusals = 0
        while true {
            do { return try await respondOnce(request) } catch ServerError.offline where Connection.waits && refusals < 4 {
                // Dalla coda delle modifiche: si riparte da questa stessa richiesta.
                if !Connection.shared.isOffline { refusals += 1 }
                try await Connection.shared.wait()
            }
        }
    }

    private func respondOnce(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let path = request.url?.path() ?? "", isRead = request.httpMethod == "GET"
        // Rete di sicurezza: finché si prova, i dati veri non si possono modificare da qui.
        if source.isReadOnly, !isRead, !Self.isHarmless(path) { throw ServerError.readOnly }
        let token = session?.token
        let (data, response) = try await load(request)
        if response.statusCode == 401, path != "/api/auth/change-password" {
            // Una risposta in ritardo della sessione di prima non fa uscire da quella nuova.
            if token == session?.token {
                forgetSession()
                onUnauthorized?()
            }
            throw ServerError.unauthorized
        }
        guard (200..<300).contains(response.statusCode) else { throw Self.error(data, response.statusCode) }
        take(response)
        return (data, response)
    }

    /// Le chiamate che non cambiano i dati dell'impresa: accesso e domande all'IA.
    private static func isHarmless(_ path: String) -> Bool {
        ["/api/auth/login", "/api/auth/logout", "/api/ai/chat", "/api/ai/help", "/api/ai/improve-description",
         "/api/ai/proofread", "/api/ai/suggest-price"].contains(path)
    }

    private func load(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        var request = request
        var cookies = session.map { ["dieffe_session=\($0.token)"] } ?? []
        if let adminToken { cookies.append("dieffe_admin_token=\(adminToken)") }
        if !cookies.isEmpty { request.setValue(cookies.joined(separator: "; "), forHTTPHeaderField: "Cookie") }
        do {
            let (data, response) = try await network.data(for: request)
            guard let response = response as? HTTPURLResponse else { throw ServerError.message("Risposta non valida.", status: 0) }
            // Il server è spento o sovraccarico. L'IA e i documenti hanno i loro tempi: lì è un errore normale.
            let path = request.url?.path() ?? ""
            if Self.isDown(response.statusCode), !path.hasPrefix("/api/ai/"), !path.hasPrefix("/api/export/") {
                Task { await Connection.shared.check() }
                throw Self.isRepeatable(request) ? ServerError.offline(source) : .interrupted
            }
            return (data, response)
        } catch let error as URLError where error.code != .cancelled {
            // Tempo scaduto: forse è solo una richiesta lunga.
            if error.code == .timedOut { Task { await Connection.shared.check() } } else { Connection.shared.lost() }
            let mayHaveArrived = [.timedOut, .networkConnectionLost, .badServerResponse, .cannotParseResponse].contains(error.code)
            throw mayHaveArrived && !Self.isRepeatable(request) ? ServerError.interrupted : .offline(source)
        }
    }

    /// Rifarla non crea doppioni. Sezioni e voci portano il loro id: anche con POST è lo stesso.
    private static func isRepeatable(_ request: URLRequest) -> Bool {
        let path = request.url?.path() ?? ""
        return request.httpMethod != "POST" || path.hasSuffix("/items") || path.hasSuffix("/sections")
    }

    private static func error(_ data: Data, _ status: Int) -> ServerError {
        let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        return .message(json?["error"] as? String ?? (status == 403 ? "Non hai i permessi per farlo." : "Il server ha risposto con un errore (\(status)). Riprova."),
                        status: status)
    }

    /// Fuori dal filo principale: gli elenchi possono essere lunghi.
    @concurrent
    nonisolated private static func decode<T: Decodable & Sendable>(_ data: Data) async throws -> T {
        do { return try JSONDecoder().decode(T.self, from: data) } catch {
            throw ServerError.message("Il server ha risposto in un modo che non riconosco.", status: 200)
        }
    }
}

// MARK: - Date e id

/// Le date del server: «2026-10-10», «2026-10-10 12:34:56.7+00», «2026-10-10T12:34:56.789Z».
enum ServerDate {
    static func parse(_ raw: String?) -> Date? {
        guard let raw, let day = day(raw) else { return nil }
        let c = Array(raw.utf8)
        guard c.count >= 19 else { return Day.date(day) }
        func two(_ i: Int) -> Int { Int(c[i] &- 48) * 10 + Int(c[i + 1] &- 48) }
        var seconds = Double(day) * 86_400 + Double(two(11) * 3600 + two(14) * 60 + two(17))
        var i = 19
        if i < c.count, c[i] == UInt8(ascii: ".") {
            i += 1
            var unit = 0.1
            while i < c.count, (48...57).contains(c[i]) {
                seconds += Double(c[i] - 48) * unit
                unit /= 10
                i += 1
            }
        }
        // Senza fuso è già l'ora universale.
        if i + 2 < c.count, c[i] == UInt8(ascii: "+") || c[i] == UInt8(ascii: "-") {
            let minutes = i + 4 < c.count ? two(c[i + 3] == UInt8(ascii: ":") && i + 5 < c.count ? i + 4 : i + 3) : 0
            seconds -= Double(two(i + 1) * 3600 + minutes * 60) * (c[i] == UInt8(ascii: "+") ? 1 : -1)
        }
        return Date(timeIntervalSince1970: seconds)
    }

    /// Solo il giorno, come numero (vedi `Day`).
    private static func day(_ raw: String) -> Int? {
        let parts = raw.prefix(10).split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3, (1...12).contains(parts[1]), (1...31).contains(parts[2]) else { return nil }
        return Day.make(year: parts[0], month: parts[1], day: parts[2])
    }

    /// Il giorno di calendario: di una data, o di un momento visto da qui.
    static func calendarDay(_ raw: String?) -> Int? {
        guard let raw else { return nil }
        return raw.utf8.count <= 10 ? day(raw) : parse(raw).map(Day.of)
    }

    /// «2026-10-10»
    static func text(_ day: Int) -> String {
        let parts = Day.parts(day)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }
}

/// Un id nuovo, nello stesso formato del server (16 byte in esadecimale).
func newID() -> String { (0..<16).map { _ in String(format: "%02x", UInt8.random(in: 0...255)) }.joined() }
