import SwiftUI

/// Le tre linguette del pannello di destra (scelta di Thomas).
enum InspectorTab: String, CaseIterable, Identifiable {
    case summary, survey, assistant
    var id: String { rawValue }

    var title: String {
        switch self {
        case .summary: "Riepilogo"
        case .survey: "Sopralluogo"
        case .assistant: "Assistente"
        }
    }
}

/// Stato della schermata, non del preventivo: cosa è aperto, dove va il cursore.
@Observable
@MainActor
final class EditorUI {
    /// Grassetto, corsivo, elenchi: agisce sulla descrizione in cui si scrive.
    let formatter = RichFormatter()
    /// Dove mettere il cursore appena la voce o la sezione nuova è sullo schermo.
    var pendingFocus: EditorField?
    /// Sezione con la ricerca nel listino aperta (⌘L).
    var priceListSection: String?
    /// Ultima voce e sezione in cui si è lavorato: ci agiscono menu e scorciatoie.
    var activeItem: String?
    var activeSection: String?
    var showPDF = false
    var confirmTrash = false
    var sectionToDelete: String?
    var toast: String?
    var collapsedSections: Set<String> = []
}
