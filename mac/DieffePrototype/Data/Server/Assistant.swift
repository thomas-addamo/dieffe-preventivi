import Foundation

/// Le domande all'intelligenza artificiale: le stesse API del sito.
@MainActor
enum Assistant {
    /// L'assistente edile del pannello del preventivo.
    static func ask(_ chat: [ChatMessage]) async throws -> String {
        struct Reply: Decodable, Sendable { let reply: String }
        return try await Server.shared.send("POST", "/api/ai/chat", ["messages": messages(chat, last: 20, length: 3000)], as: Reply.self).reply
    }

    /// Come si usa l'app: il server risponde con la guida dell'app per Mac.
    static func help(_ chat: [ChatMessage]) async throws -> String {
        struct Reply: Decodable, Sendable { let answer: String }
        return try await Server.shared.send("POST", "/api/ai/help", ["messages": messages(chat, last: 10, length: 2000)], as: Reply.self).answer
    }

    private static func messages(_ chat: [ChatMessage], last: Int, length: Int) -> [[String: String]] {
        chat.suffix(last).map { ["role": $0.isUser ? "user" : "assistant", "content": String($0.text.prefix(length))] }
    }

    // MARK: Voci

    /// Il prezzo proposto per una voce, con il perché.
    struct Suggestion: Decodable, Equatable, Sendable {
        struct Range: Decodable, Equatable, Sendable { let min: Double, max: Double }
        let unitOfMeasure: String, unitPrice: Double
        let shortLabel: String?, improvedDescription: String?
        let suggestedQuantity: Double?
        let confidence: String?, priceSource: String?
        let priceRange: Range?
        let reasoning: String?

        var isReliable: Bool { confidence == "high" || confidence == "medium" }
        var source: String { priceSource == "storico" ? "Dai tuoi preventivi" : "Prezzo di mercato" }
        /// «Intervallo 35,00 € – 50,00 € · affidabilità alta»
        var details: String? {
            let range = priceRange.map { "Intervallo \(Format.currency($0.min)) – \(Format.currency($0.max))" }
            let trust = confidence.map { "affidabilità \($0 == "high" ? "alta" : $0 == "medium" ? "media" : "bassa")" }
            let parts = [range, trust].compactMap(\.self)
            return parts.isEmpty ? nil : parts.joined(separator: " · ")
        }
    }

    static func suggestion(for description: String) async throws -> Suggestion {
        struct Reply: Decodable, Sendable { let suggestion: Suggestion }
        return try await Server.shared.send("POST", "/api/ai/suggest-price", ["description": String(description.prefix(500))], as: Reply.self).suggestion
    }

    /// La descrizione riscritta meglio. Il server accetta fino a 500 caratteri: le più
    /// lunghe si correggono senza riscriverle, così non se ne perde un pezzo.
    static func improved(_ source: String) async throws -> String {
        struct Reply: Decodable, Sendable { let improvedDescription: String }
        let plain = RichText.plain(source).trimmingCharacters(in: .whitespacesAndNewlines)
        guard plain.utf16.count <= 500 else { return try await proofread(source) }
        return try await Server.shared.send("POST", "/api/ai/improve-description", ["description": plain], as: Reply.self).improvedDescription
    }

    /// Solo gli errori: ortografia, punteggiatura, maiuscole. Uguale = era già giusto.
    static func proofread(_ text: String) async throws -> String {
        struct Reply: Decodable, Sendable {
            struct Change: Decodable, Sendable {}
            let corrected: String, changes: [Change]
        }
        guard text.utf16.count <= 5000 else { throw ServerError.message("Il testo è troppo lungo per l'assistente.", status: 0) }
        let reply = try await Server.shared.send("POST", "/api/ai/proofread", ["text": text], as: Reply.self)
        return reply.changes.isEmpty ? text : reply.corrected
    }
}
