import Foundation

/// Da dove arrivano i dati. Nelle versioni di prova si sceglie nella schermata di
/// accesso; l'app pubblicata userà solo quelli veri.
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

    static var saved: DataSource {
        UserDefaults.standard.string(forKey: key).flatMap(DataSource.init) ?? .copy
    }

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
        self == .copy ? URL(string: "http://localhost:3847")! : URL(string: "https://dieffe-preventivi.vercel.app")!
    }

    var isLive: Bool { self != .demo }
    var isReadOnly: Bool { self == .real }
}

enum AppInfo {
    static var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "5.0.0" }
    /// Il server riconosce l'app da qui: guida dell'assistente e sessioni attive.
    static var userAgent: String { "DieffeMac/\(version) (nativa)" }
}
