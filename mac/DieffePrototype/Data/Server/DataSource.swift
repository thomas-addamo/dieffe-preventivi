import Foundation

/// Da dove arrivano i dati. L'app installata usa solo quelli veri; nelle versioni di
/// prova (Debug) si sceglie nella schermata di accesso, e quelli veri si guardano e basta.
/// Per le prove da riga di comando: `-DieffeSource demo | copy | real`.
enum DataSource: String, CaseIterable, Identifiable {
    /// Copia del database su questo Mac: si può modificare tutto.
    case copy
    /// I dati dell'impresa: per ora si guardano e basta.
    case real
    /// Dati inventati, senza server.
    case demo

    static let key = "DieffeSource"
    var id: String { rawValue }

    #if DEBUG
    static let canChoose = true
    static var saved: DataSource { UserDefaults.standard.string(forKey: key).flatMap(DataSource.init) ?? .copy }
    var isReadOnly: Bool { self == .real }
    #else
    static let canChoose = false
    static var saved: DataSource { .real }
    var isReadOnly: Bool { false }
    #endif

    var label: String {
        switch self {
        case .copy: "Copia di prova"
        case .real: "Dati veri"
        case .demo: "Dimostrazione"
        }
    }

    var detail: String {
        switch self {
        case .copy: "Una copia dei tuoi dati: modifica pure tutto, quelli veri non cambiano."
        case .real: "I dati di oggi, in sola lettura: niente può rovinarsi."
        case .demo: "Dati inventati, senza accesso."
        }
    }

    var symbol: String {
        switch self {
        case .copy: "flask"
        case .real: "checkmark.shield"
        case .demo: "theatermasks"
        }
    }

    var baseURL: URL {
        guard self == .copy else { return URL(string: "https://dieffe-preventivi.vercel.app")! }
        #if DEBUG
        // Per le prove: un altro indirizzo su questo Mac.
        if let port = UserDefaults.standard.string(forKey: "DieffeCopyPort").flatMap(Int.init) { return URL(string: "http://localhost:\(port)")! }
        #endif
        return URL(string: "http://localhost:3847")!
    }

    var isLive: Bool { self != .demo }
}

enum AppInfo {
    static var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "5.0.0" }
    /// Lo stesso testo del file dell'app (`project.yml`).
    static var copyright: String { Bundle.main.object(forInfoDictionaryKey: "NSHumanReadableCopyright") as? String ?? "" }
    /// Il server riconosce l'app da qui: guida dell'assistente e sessioni attive.
    static var userAgent: String { "DieffeMac/\(version) (nativa)" }
}
