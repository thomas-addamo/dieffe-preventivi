import Foundation

/// Le sezioni della tab bar nativa: le stesse della tab bar mobile del sito
/// (src/components/shared/mobile/MobileTabBar.tsx), con i Cantieri quando la
/// Gestione Cantieri è attiva e le Impostazioni, che contengono il profilo.
enum AppTab: String, CaseIterable, Identifiable, Hashable {
    case home, clienti, cantieri, impostazioni, altro
    /// Non è una sezione: il tap apre "Nuovo preventivo" nella Home.
    case nuovo

    var id: String { rawValue }


    var title: String {
        switch self {
        case .home: "Home"
        case .clienti: "Clienti"
        case .cantieri: "Cantieri"
        case .impostazioni: "Impostazioni"
        case .altro: "Altro"
        case .nuovo: "Nuovo"
        }
    }

    var symbol: String {
        switch self {
        case .home: "house"
        case .clienti: "person.2"
        case .cantieri: "hammer"
        case .impostazioni: "gearshape"
        case .altro: "square.grid.2x2"
        case .nuovo: "plus"
        }
    }

    var path: String {
        switch self {
        case .home: "/dashboard"
        case .clienti: "/clienti"
        case .cantieri: "/cantieri"
        case .impostazioni: "/profilo"
        case .altro: "/altro"
        case .nuovo: "/dashboard?nuovo=1"
        }
    }
}
