import Foundation

// Quello che il server manda e riceve per i preventivi (`/api/app/home`,
// `/api/app/clients`, `/api/quotes/…`), e come diventa i modelli dell'app.

enum Wire {
    struct ID: Decodable, Sendable { let id: String }

    struct Home: Decodable, Sendable {
        struct User: Decodable, Sendable { let id: String, name: String, email: String?, role: String }
        struct Features: Decodable, Sendable { let sites: Bool? }
        let user: User
        let features: Features?
        let quotes: [Quote]
    }

    struct Quote: Decodable, Sendable {
        let id: String, code: String, title: String, status: String
        let createdAt: String, updatedAt: String
        let clientId: String?, clientName: String?
        let authorName: String, kind: String
        let parentQuoteId: String?
        let total: Double
        let publicLinkActive: Bool

        var summary: QuoteSummary {
            QuoteSummary(id: id, code: code, title: title, status: QuoteStatus(rawValue: status) ?? .draft,
                         createdAt: ServerDate.parse(createdAt) ?? .now, updatedAt: ServerDate.parse(updatedAt) ?? .now,
                         clientID: clientId, clientName: clientId == nil ? nil : clientName?.trimmed, authorName: authorName,
                         isExtra: kind == "extra", parentID: parentQuoteId, total: total, publicLinkActive: publicLinkActive)
        }
    }

    struct Trashed: Decodable, Sendable {
        let id: String, code: String, title: String, status: String
        let deletedAt: String?, clientName: String?, authorName: String
        /// Aggiunti per l'app Mac: sui server più vecchi mancano.
        let kind: String?, parentQuoteId: String?

        var record: TrashedQuote {
            let deleted = ServerDate.parse(deletedAt) ?? .now
            return TrashedQuote(quote: QuoteSummary(id: id, code: code, title: title, status: QuoteStatus(rawValue: status) ?? .draft,
                                                    createdAt: deleted, updatedAt: deleted, clientName: clientName?.trimmed, authorName: authorName,
                                                    isExtra: kind == "extra", parentID: parentQuoteId, total: 0), deletedAt: deleted)
        }
    }

    struct Client: Decodable, Sendable {
        let id: String, name: String
        let address: String?, vatNumber: String?, email: String?, phone: String?, notes: String?
        let createdAt: String?

        var record: ClientRecord {
            ClientRecord(id: id, name: name.trimmed ?? name, email: email?.trimmed, phone: phone?.trimmed, address: address?.trimmed,
                         vatNumber: vatNumber?.trimmed, notes: notes?.trimmed, createdAt: ServerDate.parse(createdAt) ?? .distantPast)
        }
    }

    // MARK: Il preventivo aperto

    struct Detail: Decodable, Sendable {
        struct Party: Decodable, Sendable { let id: String, name: String }
        struct Lock: Decodable, Sendable { let reason: String?, requestedAt: String?, canRelock: Bool? }
        struct Signature: Decodable, Sendable {
            let signerName: String, signedAt: String?, action: String
            let signerEmail: String?, ipAddress: String?, signatureDataUrl: String?
            let ipConsent: Bool?, privacyConsent: Bool?

            var value: EditorSignature {
                EditorSignature(signerName: signerName, date: ServerDate.parse(signedAt) ?? .now, accepted: action == "accepted",
                                email: signerEmail?.trimmed, ipAddress: ipAddress?.trimmed, ipConsent: ipConsent,
                                privacyConsent: privacyConsent, image: signatureDataUrl?.trimmed)
            }
        }
        struct Section: Decodable, Sendable {
            let id: String, code: String, title: String
            let description: String?, sectionNote: String?
            let orderIndex: Int
            let isOptional: Bool, isOptionalIncluded: Bool, lumpSum: Bool
            let lumpSumPrice: Double?
            let items: [Item]
        }
        struct Item: Decodable, Sendable {
            struct Image: Decodable, Sendable { let id: String, cloudinaryUrl: String }
            let id: String
            let description: String?, unitOfMeasure: String?
            let quantity: Double?, unitPrice: Double?, discount: Double?
            let notes: String?
            let orderIndex: Double?
            let images: [Image]?
        }

        let id: String, code: String, title: String, status: String
        let clientId: String?
        let client: Party?
        let projectAddress: String?
        let vatRate: Double
        let discountType: String?, discountValue: Double?
        let notes: String?, paymentTerms: String?, validUntil: String?
        let isLocked: Bool
        let kind: String, parentQuoteId: String?
        let createdAt: String
        let publicToken: String?, publicTokenExpiresAt: String?
        let author: Party?
        let siteLogistics: Int?
        let sections: [Section]
        let signature: Signature?
        let lock: Lock?

        /// I posti di sezioni e voci così come sono nel database (-1 = da rimettere in fila).
        var places: [String: Int] {
            var places: [String: Int] = [:]
            for section in sections {
                places[section.id] = section.orderIndex
                for item in section.items { places[item.id] = item.orderIndex.flatMap { Int(exactly: $0) } ?? -1 }
            }
            return places
        }

        var linkExpiry: Date? {
            publicToken == nil ? nil : ServerDate.parse(publicTokenExpiresAt).flatMap { $0 > .now ? $0 : nil }
        }

        var quote: EditorQuote {
            let status = QuoteStatus(rawValue: status) ?? .draft
            return EditorQuote(
                id: id, code: code, title: title, status: status, clientID: client?.id, clientName: client?.name.trimmed,
                siteAddress: projectAddress ?? "", validUntil: ServerDate.parse(validUntil), vatRate: vatRate,
                discountType: discountType.flatMap(DiscountType.init), discountValue: discountValue ?? 0,
                notes: notes ?? "", paymentTerms: paymentTerms ?? "", isLocked: isLocked,
                lockOverride: lock?.canRelock ?? false, isSiteCompleted: lock?.reason == "completed",
                unlockRequestedAt: ServerDate.parse(lock?.requestedAt),
                isExtra: kind == "extra", parentID: parentQuoteId, authorName: author?.name ?? "—",
                createdAt: ServerDate.parse(createdAt) ?? .now, publicLinkActive: linkExpiry != nil, publicLinkExpiry: linkExpiry,
                sections: sections.sorted { $0.orderIndex < $1.orderIndex }.map(\.section),
                logistics: siteLogistics, survey: [],
                signature: signature?.value)
        }
    }

    /// Il pannello del sopralluogo.
    struct Survey: Decodable, Sendable {
        struct Note: Decodable, Sendable { let id: String, body: String, createdAt: String, userName: String? }
        struct Photo: Decodable, Sendable { let id: String, url: String, caption: String?, quoteId: String? }
        let logistics: Int?
        let notes: [Note]
        let photos: [Photo]

        var surveyNotes: [SurveyNote] {
            notes.map { SurveyNote(id: $0.id, text: $0.body, author: $0.userName ?? "—", date: ServerDate.parse($0.createdAt) ?? .now) }
        }
        var images: [ItemImage] { photos.map { ItemImage(id: $0.id, url: URL(string: $0.url)) } }
    }
}

extension Wire.Detail.Section {
    var section: EditorSection {
        EditorSection(id: id, code: code, title: title, detail: description, note: sectionNote ?? "", isOptional: isOptional,
                      isOptionalIncluded: isOptionalIncluded, lumpSum: lumpSum, lumpSumPrice: lumpSumPrice ?? 0,
                      items: items.sorted { ($0.orderIndex ?? 0) < ($1.orderIndex ?? 0) }.map(\.item))
    }
}

extension Wire.Detail.Item {
    var item: EditorItem {
        EditorItem(id: id, description: description ?? "", unit: unitOfMeasure ?? "n°", quantity: quantity ?? 1, unitPrice: unitPrice ?? 0,
                   discount: discount ?? 0, notes: notes, images: (images ?? []).map { ItemImage(id: $0.id, url: URL(string: $0.cloudinaryUrl)) })
    }
}

extension EditorSection {
    func json(order: Int) -> JSON {
        ["id": id, "code": code.trimmed ?? "A", "title": title.trimmed ?? "Senza titolo", "description": detail, "sectionNote": note.trimmed,
         "orderIndex": order, "isOptional": isOptional, "isOptionalIncluded": isOptionalIncluded,
         "lumpSum": lumpSum, "lumpSumPrice": lumpSum || lumpSumPrice != 0 ? max(0, lumpSumPrice) : nil]
    }
}

extension EditorItem {
    func json(section: String, order: Int) -> JSON {
        ["id": id, "sectionId": section, "description": description, "unitOfMeasure": unit, "quantity": quantity,
         "unitPrice": unitPrice, "discount": discount, "notes": notes, "orderIndex": order]
    }
}

extension String {
    /// Senza spazi ai lati; `nil` se non resta niente (nel database certi campi vuoti sono "").
    var trimmed: String? {
        let text = trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }
}
