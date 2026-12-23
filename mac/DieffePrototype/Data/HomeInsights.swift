import Foundation

/// Numeri della Home calcolati dall'elenco dei preventivi, con le stesse regole
/// dell'iPhone (ios/Dieffe/Native/Home/HomeInsights.swift) e del sito:
/// «accettato nel mese» usa la data di ultima modifica; valori IVA esclusa.
struct HomeInsights {
    struct Month: Identifiable {
        let start: Date
        let accepted: Double
        var id: Date { start }
    }

    struct FollowUp: Identifiable {
        let quote: QuoteSummary
        let days: Int
        var id: String { quote.id }
        var isDraft: Bool { quote.status == .draft }
    }

    let acceptedThisMonth: Int
    let acceptedValueThisMonth: Double
    let pending: Int
    let pendingValue: Double
    let drafts: Int
    /// Accettati / (accettati + rifiutati) degli ultimi 12 mesi; nil senza risposte.
    let acceptanceRate: Double?
    /// Ultimi 6 mesi, dal più vecchio.
    let months: [Month]
    /// Inviati senza risposta da almeno `followUpDays` giorni, poi bozze ferme
    /// da almeno `staleDraftDays`; i più vecchi prima.
    let followUps: [FollowUp]

    static let followUpDays = 7
    static let staleDraftDays = 14

    init(_ quotes: [QuoteSummary], now: Date = .now, calendar: Calendar = .current) {
        let quotes = quotes.filter { !$0.isExtra }
        func days(since date: Date) -> Int { calendar.dateComponents([.day], from: date, to: now).day ?? 0 }
        let monthStart = calendar.dateInterval(of: .month, for: now)?.start ?? now

        let acceptedNow = quotes.filter { $0.status == .accepted && $0.updatedAt >= monthStart }
        acceptedThisMonth = acceptedNow.count
        acceptedValueThisMonth = acceptedNow.reduce(0) { $0 + $1.total }

        let sent = quotes.filter { $0.status == .sent }
        pending = sent.count
        pendingValue = sent.reduce(0) { $0 + $1.total }
        drafts = quotes.filter { $0.status == .draft }.count

        let yearAgo = calendar.date(byAdding: .month, value: -12, to: now) ?? now
        let answered = quotes.filter { ($0.status == .accepted || $0.status == .rejected) && $0.updatedAt >= yearAgo }
        acceptanceRate = answered.isEmpty ? nil
            : Double(answered.filter { $0.status == .accepted }.count) / Double(answered.count)

        months = (0..<6).reversed().compactMap { back -> Month? in
            guard let start = calendar.date(byAdding: .month, value: -back, to: monthStart),
                  let interval = calendar.dateInterval(of: .month, for: start) else { return nil }
            let accepted = quotes
                .filter { $0.status == .accepted && interval.contains($0.updatedAt) }
                .reduce(0) { $0 + $1.total }
            return Month(start: interval.start, accepted: accepted)
        }

        let waiting = sent.map { FollowUp(quote: $0, days: days(since: $0.updatedAt)) }
            .filter { $0.days >= Self.followUpDays }
            .sorted { $0.days > $1.days }
        let stale = quotes.filter { $0.status == .draft }
            .map { FollowUp(quote: $0, days: days(since: $0.updatedAt)) }
            .filter { $0.days >= Self.staleDraftDays }
            .sorted { $0.days > $1.days }
        followUps = Array((waiting + stale).prefix(4))
    }
}
