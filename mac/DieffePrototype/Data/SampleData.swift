import Foundation

/// Dati finti del prototipo: nomi e cifre inventati, nessun dato reale.
enum SampleData {
    private static func day(_ offset: Int) -> Date {
        Calendar.current.date(byAdding: .day, value: -offset, to: .now) ?? .now
    }

    static let quotes: [QuoteSummary] = [
        .init(id: "q1", code: "P-2026-118", title: "Ristrutturazione bagno padronale", status: .draft,
              createdAt: day(0), clientName: "Famiglia Bianchi", authorName: "Thomas", total: 18_450),
        .init(id: "q2", code: "P-2026-117", title: "Rifacimento facciata condominio via Roma 12", status: .sent,
              createdAt: day(2), clientName: "Condominio Le Querce", authorName: "Thomas", total: 64_200,
              publicLinkActive: true),
        .init(id: "q3", code: "P-2026-116", title: "Cucina open space e demolizione tramezzo", status: .accepted,
              createdAt: day(4), clientName: "Marco Rossi", authorName: "Davide", total: 27_890),
        .init(id: "q4", code: "P-2026-116-E1", title: "Extra: punti luce aggiuntivi", status: .draft,
              createdAt: day(1), clientName: "Marco Rossi", authorName: "Davide", isExtra: true, parentID: "q3",
              total: 1_240),
        .init(id: "q5", code: "P-2026-115", title: "Cappotto termico e serramenti", status: .sent,
              createdAt: day(6), clientName: "Villa Ferri", authorName: "Thomas", total: 41_760),
        .init(id: "q6", code: "P-2026-114", title: "Impermeabilizzazione terrazzo", status: .accepted,
              createdAt: day(9), clientName: "Giulia Conti", authorName: "Thomas", total: 9_320),
        .init(id: "q7", code: "P-2026-113", title: "Pavimenti in gres effetto legno, 120 m²", status: .rejected,
              createdAt: day(12), clientName: "Studio Marini", authorName: "Davide", total: 14_980),
        .init(id: "q8", code: "P-2026-112", title: "Rifacimento impianto elettrico appartamento", status: .accepted,
              createdAt: day(15), clientName: "Famiglia Bianchi", authorName: "Thomas", total: 12_400),
        .init(id: "q9", code: "P-2026-111", title: "Tinteggiatura vano scala", status: .archived,
              createdAt: day(30), clientName: "Condominio Le Querce", authorName: "Thomas", total: 3_850),
        .init(id: "q10", code: "P-2026-110", title: "Bagno di servizio con doccia filo pavimento", status: .sent,
              createdAt: day(18), clientName: "Anna Galli", authorName: "Davide", total: 11_630),
    ]

    /// Gli ultimi aperti, dal più recente.
    static let recentIDs = ["q1", "q3", "q2", "q5", "q8"]

    static let trashCount = 2
    static let unreadNotifications = 3
}
