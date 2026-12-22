import Foundation

/// Dati finti del prototipo: nomi e cifre inventati, nessun dato reale.
enum SampleData {
    private static func day(_ offset: Int) -> Date {
        Calendar.current.date(byAdding: .day, value: -offset, to: .now) ?? .now
    }

    static let quotes: [QuoteSummary] = [
        .init(id: "q1", code: "P-2026-118", title: "Ristrutturazione bagno padronale", status: .draft,
              createdAt: day(0), updatedAt: day(0), clientName: "Famiglia Bianchi", authorName: "Thomas", total: 7_636.5),
        .init(id: "q2", code: "P-2026-117", title: "Rifacimento facciata condominio via Roma 12", status: .sent,
              createdAt: day(2), updatedAt: day(9), clientName: "Condominio Le Querce", authorName: "Thomas", total: 64_200,
              publicLinkActive: true),
        .init(id: "q3", code: "P-2026-116", title: "Cucina open space e demolizione tramezzo", status: .accepted,
              createdAt: day(4), updatedAt: day(3), clientName: "Marco Rossi", authorName: "Davide", total: 27_890),
        .init(id: "q4", code: "P-2026-116-E1", title: "Extra: punti luce aggiuntivi", status: .draft,
              createdAt: day(1), updatedAt: day(1), clientName: "Marco Rossi", authorName: "Davide", isExtra: true, parentID: "q3",
              total: 1_240),
        .init(id: "q17", code: "P-2026-116-E2", title: "Extra: nicchia in cartongesso con luce LED", status: .sent,
              createdAt: day(0), updatedAt: day(0), clientName: "Marco Rossi", authorName: "Davide", isExtra: true, parentID: "q3",
              total: 860),
        .init(id: "q5", code: "P-2026-115", title: "Cappotto termico e serramenti", status: .sent,
              createdAt: day(6), updatedAt: day(6), clientName: "Villa Ferri", authorName: "Thomas", total: 41_760),
        .init(id: "q6", code: "P-2026-114", title: "Impermeabilizzazione terrazzo", status: .accepted,
              createdAt: day(9), updatedAt: day(8), clientName: "Giulia Conti", authorName: "Thomas", total: 9_320),
        .init(id: "q7", code: "P-2026-113", title: "Pavimenti in gres effetto legno, 120 m²", status: .rejected,
              createdAt: day(12), updatedAt: day(11), clientName: "Studio Marini", authorName: "Davide", total: 14_980),
        .init(id: "q8", code: "P-2026-112", title: "Rifacimento impianto elettrico appartamento", status: .accepted,
              createdAt: day(15), updatedAt: day(14), clientName: "Famiglia Bianchi", authorName: "Thomas", total: 12_400),
        .init(id: "q9", code: "P-2026-111", title: "Tinteggiatura vano scala", status: .archived,
              createdAt: day(30), updatedAt: day(30), clientName: "Condominio Le Querce", authorName: "Thomas", total: 3_850),
        .init(id: "q10", code: "P-2026-110", title: "Bagno di servizio con doccia filo pavimento", status: .sent,
              createdAt: day(18), updatedAt: day(16), clientName: "Anna Galli", authorName: "Davide", total: 11_630),
        // Mesi passati: danno forma al grafico della Home.
        .init(id: "q11", code: "P-2026-104", title: "Ristrutturazione completa trilocale", status: .accepted,
              createdAt: day(40), updatedAt: day(35), clientName: "Luca Moretti", authorName: "Thomas", total: 58_900),
        .init(id: "q18", code: "P-2026-104-E1", title: "Extra: rifacimento balcone e soglie in pietra", status: .accepted,
              createdAt: day(33), updatedAt: day(30), clientName: "Luca Moretti", authorName: "Thomas", isExtra: true,
              parentID: "q11", total: 4_350),
        .init(id: "q19", code: "P-2026-104-E2", title: "Extra: tinteggiatura delle camere", status: .accepted,
              createdAt: day(26), updatedAt: day(24), clientName: "Luca Moretti", authorName: "Thomas", isExtra: true,
              parentID: "q11", total: 2_180),
        .init(id: "q20", code: "P-2026-095-E1", title: "Extra: gronde e pluviali in rame", status: .rejected,
              createdAt: day(80), updatedAt: day(75), clientName: "Agriturismo Il Poggio", authorName: "Thomas", isExtra: true,
              parentID: "q13", total: 5_600),
        .init(id: "q12", code: "P-2026-099", title: "Sostituzione caldaia e radiatori", status: .accepted,
              createdAt: day(70), updatedAt: day(64), clientName: "Villa Ferri", authorName: "Davide", total: 16_300),
        .init(id: "q13", code: "P-2026-095", title: "Copertura in legno lamellare", status: .accepted,
              createdAt: day(96), updatedAt: day(90), clientName: "Agriturismo Il Poggio", authorName: "Thomas",
              total: 47_500),
        .init(id: "q14", code: "P-2026-090", title: "Bagno ospiti e lavanderia", status: .accepted,
              createdAt: day(128), updatedAt: day(121), clientName: "Anna Galli", authorName: "Davide", total: 13_700),
        .init(id: "q15", code: "P-2026-086", title: "Recinzione e cancello carraio", status: .rejected,
              createdAt: day(150), updatedAt: day(140), clientName: "Studio Marini", authorName: "Thomas", total: 8_900),
        .init(id: "q16", code: "P-2026-081", title: "Massetti e sottofondi capannone", status: .accepted,
              createdAt: day(160), updatedAt: day(152), clientName: "Logistica Est", authorName: "Thomas",
              total: 36_200),
    ]

    /// Gli ultimi aperti, dal più recente.
    static let recentIDs = ["q1", "q3", "q2", "q5", "q8"]

    static let trash: [TrashedQuote] = [
        .init(quote: .init(id: "t1", code: "P-2026-109", title: "Rifacimento tetto e coibentazione", status: .sent,
                           createdAt: day(41), updatedAt: day(20), clientName: "Agriturismo Il Poggio", authorName: "Thomas", total: 38_400),
              deletedAt: day(2)),
        .init(quote: .init(id: "t2", code: "P-2026-109-E1", title: "Extra: lucernari e scala retrattile", status: .draft,
                           createdAt: day(30), updatedAt: day(21), clientName: "Agriturismo Il Poggio", authorName: "Thomas",
                           isExtra: true, parentID: "t1", total: 5_150),
              deletedAt: day(2)),
        .init(quote: .init(id: "t3", code: "P-2026-106", title: "Controsoffitto e faretti negozio", status: .rejected,
                           createdAt: day(52), updatedAt: day(33), clientName: "Studio Marini", authorName: "Davide", total: 6_780),
              deletedAt: day(11)),
        .init(quote: .init(id: "t4", code: "P-2026-101", title: "Prova preventivo bagno (doppione)", status: .draft,
                           createdAt: day(66), updatedAt: day(60), clientName: nil, authorName: "Davide", total: 0),
              deletedAt: day(25)),
    ].sorted(by: TrashedQuote.areInOrder)

    /// Il riassunto del giorno dell'assistente (sul server: `/api/ai/briefing`).
    static let briefing = """
    Due preventivi aspettano risposta da più di una settimana: il più grande è la facciata \
    del Condominio Le Querce (64 mila €). La bozza del bagno Bianchi è pronta da inviare. \
    In cantiere, la consegna dei radiatori di Villa Ferri è prevista per giovedì.
    """
    static let unreadNotifications = 3
}
