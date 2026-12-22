import Foundation

// I cantieri dal server (`/api/sites`).

extension Wire {
    struct Metrics: Decodable, Sendable {
        let contractNet: Double, contractGross: Double, progress: Double
        let milestonesTotal: Double, invoiced: Double, paid: Double, toInvoice: Double
        let expectedProgress: Double?, forecastEnd: String?
        let delayDays: Int, dailyBurn: Double, margin: Double
        let health: String

        var metrics: SiteMetrics {
            SiteMetrics(contractNet: contractNet, contractGross: contractGross, progress: progress, milestonesTotal: milestonesTotal, invoiced: invoiced,
                        paid: paid, toInvoice: toInvoice, expected: expectedProgress, forecastEnd: ServerDate.calendarDay(forecastEnd), delayDays: delayDays,
                        dailyBurn: dailyBurn, margin: margin, health: Self.health[health] ?? .notStarted)
        }

        private static let health: [String: SiteHealth] = [
            "pending": .pending, "not_started": .notStarted, "on_track": .onTrack, "at_risk": .atRisk, "late": .late, "done": .done,
        ]
    }

    struct SiteQuote: Decodable, Sendable {
        let id: String, code: String, title: String, status: String, kind: String
        let net: Double, vatRate: Double?

        /// Anche un preventivo nel cestino, che nell'elenco non c'è più.
        func summary(client: String?, parent: String) -> QuoteSummary {
            QuoteSummary(id: id, code: code, title: title, status: QuoteStatus(rawValue: status) ?? .draft, createdAt: .distantPast,
                         updatedAt: .distantPast, clientName: client, authorName: "", isExtra: kind == "extra",
                         parentID: kind == "extra" ? parent : nil, total: net)
        }
    }

    struct SiteList: Decodable, Sendable {
        struct Upcoming: Decodable, Sendable {
            let siteId: String, date: String, endDate: String?, title: String, type: String
        }
        let sites: [SiteItem]
        let upcoming: [Upcoming]?
    }

    struct SiteItem: Decodable, Sendable {
        let id: String, name: String, status: String, mainQuoteId: String
        let address: String?, lat: Double?, lng: Double?
        let clientName: String?
        let startDate: String?, plannedEndDate: String?
        let archivedAt: String?, archiveReason: String?
        let quotes: [SiteQuote]
        let metrics: Metrics

        func record(_ upcoming: [SiteList.Upcoming]) -> SiteRecord {
            var record = SiteRecord(id: id, quoteID: mainQuoteId, name: name, address: address?.trimmed, latitude: lat, longitude: lng,
                                    start: ServerDate.calendarDay(startDate), plannedEnd: ServerDate.calendarDay(plannedEndDate))
            record.completedOn = archiveReason == "withdrawn" ? nil : ServerDate.calendarDay(archivedAt)
            record.events = upcoming.filter { $0.siteId == id }.enumerated().map { index, event in
                SiteEvent(id: "\(id)-\(index)", day: ServerDate.calendarDay(event.date) ?? Day.today, endDay: ServerDate.calendarDay(event.endDate),
                          kind: .init(server: event.type), title: event.title)
            }
            record.remote = .init(isLoaded: false, isPending: status == "pending", isWithdrawn: archivedAt != nil && archiveReason == "withdrawn",
                                  archivedOn: ServerDate.calendarDay(archivedAt),
                                  quotes: quotes.map { $0.summary(client: clientName?.trimmed, parent: mainQuoteId) }, metrics: metrics.metrics)
            return record
        }
    }

    struct SiteDetail: Decodable, Sendable {
        struct Site: Decodable, Sendable {
            struct Insights: Decodable, Sendable {
                struct Tip: Decodable, Sendable { let title: String, body: String, priority: String }
                struct Weather: Decodable, Sendable { let date: String, rain: Double?, tmax: Double? }
                let tips: [Tip]?, weather: [Weather]?
            }
            let id: String, status: String, mainQuoteId: String, name: String
            let address: String?, lat: Double?, lng: Double?
            let startDate: String?, plannedEndDate: String?
            let dailyCost: Double?, penaltyPerDay: Double?, marginPct: Double
            let aiInsights: Insights?
            let archivedAt: String?, archiveReason: String?
        }
        struct Phase: Decodable, Sendable {
            let id: String, title: String, weight: Double, durationDays: Int?
            let plannedStart: String?, plannedEnd: String?, doneAt: String?, note: String?, source: String
        }
        struct Milestone: Decodable, Sendable {
            let id: String, quoteId: String?, label: String, percent: Double?, amount: Double?
            let trigger: String, phaseId: String?
            let reachedAt: String?, invoicedAt: String?, invoiceNumber: String?, paidAt: String?
        }
        struct Event: Decodable, Sendable { let id: String, date: String, endDate: String?, type: String, title: String, notes: String? }
        struct Note: Decodable, Sendable { let id: String, body: String, createdAt: String, updatedAt: String?, userName: String?, fromSurvey: Bool? }
        struct Photo: Decodable, Sendable { let id: String, phaseId: String?, url: String, caption: String?, userName: String?, createdAt: String }
        struct Document: Decodable, Sendable { let id: String, name: String, bytes: Int?, userName: String?, createdAt: String }

        let site: Site
        let clientName: String?
        let quotes: [SiteQuote]
        let phases: [Phase], milestones: [Milestone], events: [Event], notes: [Note]
        let photos: [Photo]?, documents: [Document]?
        let metrics: Metrics
        let setupPending: Bool
        let logistics: Int?

        var record: SiteRecord {
            func first(_ name: String?) -> String { name?.components(separatedBy: " ").first ?? "—" }
            let day = ServerDate.calendarDay
            var record = SiteRecord(id: site.id, quoteID: site.mainQuoteId, name: site.name, address: site.address?.trimmed, latitude: site.lat,
                                    longitude: site.lng, start: day(site.startDate), plannedEnd: day(site.plannedEndDate), dailyCost: site.dailyCost,
                                    penaltyPerDay: site.penaltyPerDay, marginPercent: site.marginPct, vatRate: quotes.first?.vatRate ?? 10)
            record.completedOn = site.archiveReason == "withdrawn" ? nil : day(site.archivedAt)
            record.isPrepared = !setupPending
            record.phases = phases.map {
                SitePhase(id: $0.id, title: $0.title, weight: $0.weight, days: $0.durationDays, start: day($0.plannedStart), end: day($0.plannedEnd),
                          doneOn: day($0.doneAt), note: $0.note?.trimmed, isManual: $0.source == "manual")
            }
            record.milestones = milestones.map {
                SiteMilestone(id: $0.id, quoteID: $0.quoteId, label: $0.label, percent: $0.percent, amount: $0.percent == nil ? $0.amount : nil,
                              trigger: .init(server: $0.trigger, phase: $0.phaseId), reachedOn: day($0.reachedAt), invoicedOn: day($0.invoicedAt),
                              paidOn: day($0.paidAt), invoiceNumber: $0.invoiceNumber?.trimmed)
            }
            record.events = events.map {
                SiteEvent(id: $0.id, day: day($0.date) ?? Day.today, endDay: day($0.endDate), kind: .init(server: $0.type), title: $0.title, notes: $0.notes?.trimmed)
            }
            record.notes = notes.map {
                SiteNote(id: $0.id, text: $0.body, author: first($0.userName), date: ServerDate.parse($0.createdAt) ?? .now,
                         isEdited: $0.updatedAt != nil, isFromSurvey: $0.fromSurvey ?? false)
            }
            record.advice = (site.aiInsights?.tips ?? []).map {
                SiteAdvice(title: $0.title, body: $0.body, priority: $0.priority == "alta" ? .high : $0.priority == "bassa" ? .low : .medium)
            }
            record.weather = (site.aiInsights?.weather ?? []).compactMap { item in
                day(item.date).flatMap { $0 < Day.today ? nil : SiteWeather(day: $0, high: Int((item.tmax ?? 0).rounded()), rain: item.rain ?? 0) }
            }
            record.photos = (photos ?? []).map {
                SitePhoto(id: $0.id, caption: $0.caption?.trimmed, phaseID: $0.phaseId, author: first($0.userName),
                          date: ServerDate.parse($0.createdAt) ?? .now, file: URL(string: $0.url))
            }
            record.documents = (documents ?? []).map {
                SiteDocument(id: $0.id, name: $0.name, bytes: $0.bytes ?? 0, author: first($0.userName), date: ServerDate.parse($0.createdAt) ?? .now)
            }
            record.remote = .init(isLoaded: true, isPending: site.status == "pending", isWithdrawn: site.archivedAt != nil && site.archiveReason == "withdrawn",
                                  archivedOn: day(site.archivedAt),
                                  quotes: quotes.map { $0.summary(client: clientName?.trimmed, parent: site.mainQuoteId) }, metrics: metrics.metrics,
                                  logistics: logistics)
            return record
        }
    }
}

extension SiteEvent.Kind {
    init(server: String) { self = Self(rawValue: server) ?? .other }
}

extension SiteMilestone.Trigger {
    init(server: String, phase: String?) {
        self = switch server {
        case "accept": .accept
        case "start": .start
        case "end": .end
        case "phase": phase.map(Self.phase) ?? .manual
        default: .manual
        }
    }

    var server: (name: String, phase: String?) {
        switch self {
        case .accept: ("accept", nil)
        case .start: ("start", nil)
        case .end: ("end", nil)
        case .manual: ("manual", nil)
        case .phase(let id): ("phase", id)
        }
    }
}
