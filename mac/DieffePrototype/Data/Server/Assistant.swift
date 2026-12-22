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

    struct Suggestion: Decodable, Sendable {
        let unitOfMeasure: String, unitPrice: Double, improvedDescription: String, reasoning: String
    }

    static func suggestion(for description: String) async throws -> Suggestion {
        try await Server.shared.send("POST", "/api/ai/suggest-price", ["description": String(description.prefix(500))], as: Suggestion.self)
    }

    /// Una domanda sul listino e sui preventivi passati.
    struct Found: Decodable, Sendable {
        struct Quoted: Decodable, Sendable {
            let description: String, unitOfMeasure: String?, unitPrice: Wire.Value?, quoteCode: String?, quoteId: String?, quantity: Wire.Value?, clientName: String?
        }
        struct Listed: Decodable, Sendable { let description: String, unitOfMeasure: String? }
        let quoteItems: [Quoted], listinoItems: [Listed], summary: String
    }

    static func search(_ question: String) async throws -> Found {
        var parts = URLComponents()
        parts.path = "/api/ai/search"
        parts.queryItems = [URLQueryItem(name: "q", value: question)]
        return try await Server.shared.get(parts.string ?? "/api/ai/search", as: Found.self)
    }
}
