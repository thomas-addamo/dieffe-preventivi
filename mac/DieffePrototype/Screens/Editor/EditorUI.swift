import SwiftUI

/// Le tre linguette del pannello di destra (scelta di Thomas).
enum InspectorTab: String, CaseIterable, Identifiable {
    case summary, survey, assistant
    var id: String { rawValue }

    /// L'assistente si può spegnere per tutti dalle Impostazioni.
    @MainActor static var available: [InspectorTab] {
        DataStore.shared.company.isAIEnabled ? allCases : allCases.filter { $0 != .assistant }
    }

    var title: String {
        switch self {
        case .summary: "Riepilogo"
        case .survey: "Sopralluogo"
        case .assistant: "Assistente"
        }
    }

    var index: Int { Self.allCases.firstIndex(of: self) ?? 0 }
}

/// Stato della schermata, non del preventivo: cosa è aperto, dove va il cursore.
@Observable
@MainActor
final class EditorUI {
    /// Grassetto, corsivo, elenchi: agisce sulla descrizione in cui si scrive.
    let formatter = RichFormatter()
    let drag = EditorDrag()
    let pastMatches = PastMatches()
    /// Dove mettere il cursore appena la voce o la sezione nuova è sullo schermo.
    var pendingFocus: EditorField?
    /// La voce che sta per ricevere il cursore: va costruita anche se è lontana.
    var awaitedItem: String?
    /// Sezione con la ricerca nei preventivi passati aperta (⌘L).
    var pastSection: String?
    /// Ultima voce e sezione in cui si è lavorato: ci agiscono menu e scorciatoie.
    var activeItem: String?
    var activeSection: String?
    var showPDF = false
    var confirmTrash = false
    var sectionToDelete: String?
    var toast: String?
    var toastAction: ToastAction?
    var collapsedSections: Set<String> = []
}
