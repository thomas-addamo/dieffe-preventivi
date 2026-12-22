import Foundation

// Le altre risposte del server: impostazioni, listino, notifiche, amministrazione,
// comunicazioni e cantieri. Ognuna sa diventare il modello dell'app.

extension Wire {
    struct Settings: Decodable, Sendable {
        let companyName: String
        let address: String?, vatNumber: String?, email: String?, phone: String?, website: String?
        let logoUrl: String?
        let defaultVatRate: Double
        let pdfTemplate: String, primaryColor: String, accentColor: String
        let emailFromAddress: String?
        let quotePrefix: String
        let notifyTeamOnAccept: Bool, notifyTeamOnReject: Bool, aiEnabled: Bool
        let defaultPaymentTerms: String?, defaultQuoteNotes: String?

        var company: CompanySettings {
            CompanySettings(name: companyName, vatNumber: vatNumber ?? "", phone: phone ?? "", email: email ?? "", website: website ?? "",
                            address: address ?? "", logoURL: logoUrl.flatMap(URL.init(string:)), vatRate: defaultVatRate,
                            template: .init(rawValue: pdfTemplate) ?? .classic, primaryColor: primaryColor.uppercased(), accentColor: accentColor.uppercased(),
                            paymentTerms: defaultPaymentTerms ?? "", notes: defaultQuoteNotes ?? "", senderEmail: emailFromAddress ?? "",
                            prefix: quotePrefix, notifiesOnAccept: notifyTeamOnAccept, notifiesOnReject: notifyTeamOnReject, isAIEnabled: aiEnabled)
        }
    }

    // MARK: Listino

    struct Price: Decodable, Sendable {
        let id: String, code: String?, description: String, unitOfMeasure: String, unitPrice: String
        let category: String?, subcategory: String?, notes: String?
        let isActive: Bool, pinned: Bool, source: String
        let lastUsedAt: String?, usageCount: Int, createdAt: String?

        var item: PriceItem {
            PriceItem(id: id, code: code ?? "", description: description, unit: unitOfMeasure, price: Double(unitPrice) ?? 0,
                      category: category?.trimmed ?? PriceCategory.fallback, subcategory: subcategory?.trimmed, notes: notes?.trimmed, isActive: isActive,
                      isPinned: pinned, source: source == "learned" ? .learned : source == "import" ? .imported : .manual,
                      createdAt: ServerDate.parse(createdAt) ?? .distantPast, lastUsedAt: ServerDate.parse(lastUsedAt), usageCount: usageCount)
        }
    }

    struct Tidying: Decodable, Sendable {
        struct Report: Decodable, Sendable {
            struct Merge: Decodable, Sendable { let kept: String, removed: [String] }
            let at: String
            let total: Int?, deleted: Int?, merged: Int?, categorized: Int?
            let deletedExamples: [String]?, mergedExamples: [Merge]?
            let partial: Bool?

            var report: TidyReport {
                var report = TidyReport(date: ServerDate.parse(at) ?? .now)
                report.merged = (mergedExamples ?? []).map { .init(kept: $0.kept, removed: $0.removed) }
                report.deleted = deletedExamples ?? []
                report.deletedCount = deleted ?? 0
                report.mergedCount = merged ?? 0
                report.categorized = categorized ?? 0
                report.total = total ?? 0
                return report
            }
        }
        let retentionMonths: Int
        let report: Report?
    }

    // MARK: Notifiche e amministrazione

    struct Notices: Decodable, Sendable {
        struct Notice: Decodable, Sendable {
            let id: String, userId: String, type: String, title: String
            let body: String?, link: String?, readAt: String?, createdAt: String

            var record: NotificationRecord {
                NotificationRecord(id: id, userID: userId, kind: Self.kinds[type] ?? NoticeKind(rawValue: type) ?? .system, title: title,
                                   body: body ?? "", link: link ?? "", date: ServerDate.parse(createdAt) ?? .now, isRead: readAt != nil)
            }

            private static let kinds: [String: NoticeKind] = [
                "quote_signed": .signed, "quote_rejected": .rejected, "quote_status": .status, "quote_assigned": .assigned,
                "quote_locked": .locked, "quote_unlocked": .unlocked, "quote_deleted": .deleted,
            ]
        }
        let notifications: [Notice]
    }

    struct User: Decodable, Sendable {
        let id: String, name: String, email: String, role: String
        let disabled: Bool?, createdAt: String?, lastLoginAt: String?

        var record: UserRecord {
            UserRecord(id: id, name: name, email: email, role: UserRole(rawValue: role) ?? .viewer, isDisabled: disabled ?? false,
                       createdAt: ServerDate.parse(createdAt) ?? .now, lastLogin: ServerDate.parse(lastLoginAt))
        }
    }

    struct Sessions: Decodable, Sendable {
        struct Session: Decodable, Sendable {
            let id: String, userId: String, ipAddress: String?, userAgent: String?
            let createdAt: String, expiresAt: String, isImpersonated: Bool

            var record: SessionRecord {
                SessionRecord(id: id, userID: userId, device: Device(userAgent: userAgent), ip: ipAddress ?? "—",
                              createdAt: ServerDate.parse(createdAt) ?? .now, expiresAt: ServerDate.parse(expiresAt) ?? .now, isImpersonated: isImpersonated)
            }
        }
        let currentId: String
        let sessions: [Session]
    }

    struct Access: Decodable, Sendable {
        let loginAt: String, ipAddress: String?, userAgent: String?, success: Bool
        var entry: AccessEntry {
            AccessEntry(date: ServerDate.parse(loginAt) ?? .now, ip: ipAddress ?? "—", device: Device(userAgent: userAgent), succeeded: success)
        }
    }

    struct Event: Decodable, Sendable {
        let id: String, action: String, entityType: String, entityId: String?
        let createdAt: String, userId: String?, subject: String?
        let changes: Value?

        var record: AuditRecord {
            var list: [AuditRecord.Change] = []
            if case .object(let fields) = changes {
                list = fields.sorted { $0.key < $1.key }.compactMap { key, value in
                    value.text.map { AuditRecord.Change(name: Self.names[key] ?? key, value: $0) }
                }
            }
            let what = entityType == "price_list" ? "Listino" : nil
            var title: String?
            if case .object(let fields) = changes { title = fields["code"]?.text ?? fields["title"]?.text ?? fields["name"]?.text }
            return AuditRecord(id: id, date: ServerDate.parse(createdAt) ?? .now, action: action, userID: userId,
                               subject: subject ?? title ?? what ?? "—", entityID: entityId ?? "", changes: list)
        }

        private static let names = [
            "title": "Titolo", "code": "Codice", "byAdmin": "Da un amministratore", "mustChangePassword": "Da cambiare all'accesso",
            "from": "Da", "to": "A", "reason": "Motivo", "signerName": "Firmato da", "count": "Quanti", "total": "Totale", "deleted": "Eliminate",
            "merged": "Unite", "renumbered": "Rinumerate", "categorized": "Catalogate", "usageUpdated": "Uso aggiornato", "aiUsed": "Con l'IA",
            "trigger": "Avvio", "at": "Quando", "status": "Stato", "subject": "Oggetto", "recipients": "Destinatari", "copies": "In copia",
            "parentCode": "Preventivo principale", "sourceCode": "Copiato da", "clientName": "Cliente", "summary": "Riassunto", "transcript": "Comando",
            "parentQuoteId": "Preventivo principale", "sourceId": "Copiato da", "name": "Nome", "partial": "Da continuare",
        ]
    }

    /// Un valore JSON qualunque.
    enum Value: Decodable, Sendable {
        case text(String), number(Double), flag(Bool), list([Value]), object([String: Value]), null

        init(from decoder: Decoder) throws {
            let box = try decoder.singleValueContainer()
            if box.decodeNil() { self = .null
            } else if let value = try? box.decode(Bool.self) { self = .flag(value)
            } else if let value = try? box.decode(Double.self) { self = .number(value)
            } else if let value = try? box.decode(String.self) { self = .text(value)
            } else if let value = try? box.decode([Value].self) { self = .list(value)
            } else { self = .object(try box.decode([String: Value].self)) }
        }

        var text: String? {
            switch self {
            case .text(let text): text.trimmed
            case .number(let number): ItalianNumber.string(number)
            case .flag(let flag): flag ? "Sì" : "No"
            case .list(let values): values.compactMap(\.text).joined(separator: ", ").trimmed
            case .object, .null: nil
            }
        }

        /// I numeri del database arrivano a volte come testo.
        var double: Double? {
            switch self {
            case .number(let number): number
            case .text(let text): Double(text)
            default: nil
            }
        }
    }
}

extension Device {
    /// Come `parseUserAgent` nella pagina delle sessioni sul sito.
    init(userAgent: String?) {
        let agent = userAgent ?? ""
        self = if agent.contains("DieffeiOS") { .iphone
        } else if agent.contains("DieffeMac") { .mac
        } else if agent.contains("Electron") { agent.contains("Windows") ? .windows : .mac
        } else if agent.contains("Edg/") { .edge
        } else if agent.contains("Chrome/") { .chrome
        } else if agent.contains("Safari/") { .safari
        } else { .other }
    }
}
