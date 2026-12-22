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
}
