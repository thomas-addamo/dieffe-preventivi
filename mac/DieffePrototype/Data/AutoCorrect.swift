import Foundation

/// Correzione automatica di quello che si scrive, con le regole del sito
/// (`src/lib/autocorrect-text.ts`) e dell'iPhone: prima le cose sicure qui, poi i
/// refusi con l'intelligenza artificiale. Mai sui testi già salvati.
@MainActor
enum AutoCorrect {
    /// Testi che si è voluto tenere così («Annulla»).
    static var kept: Set<String> = []
    /// Testi già riletti: non si chiede due volte.
    private static var checked: Set<String> = []
    private static var isAIMissing = false

    static func isOn(for field: EditorField) -> Bool {
        switch field {
        case .title: WritingPrefs.shared.correctsTitle
        case .notes: WritingPrefs.shared.correctsNotes
        case .item(_, .description): WritingPrefs.shared.correctsDescriptions
        default: false
        }
    }

    static func accepts(_ text: String) -> Bool {
        !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !kept.contains(text)
    }

    static func correct(_ text: String, withAI: Bool) async -> String {
        let local = localFix(text)
        guard withAI, !isAIMissing, DataStore.shared.company.isAIEnabled, isWorthAsking(local), !checked.contains(local) else { return local }
        do {
            let corrected = try await Assistant.proofread(local)
            checked.formUnion([local, corrected])
            return corrected
        } catch ServerError.message(_, let status) where status == 403 || status == 503 {
            // Spenta o non configurata: fino alla prossima apertura solo le regole di qui.
            isAIMissing = true
        } catch {}
        return local
    }

    /// Correzioni sicure, riga per riga: spazi, punteggiatura, maiuscola iniziale.
    static func localFix(_ text: String) -> String {
        text.components(separatedBy: "\n").map { line in
            let start = line.range(of: #"^\s*(?:[-•]\s+|\d{1,3}\.\s+)?"#, options: .regularExpression)?.upperBound ?? line.startIndex
            var body = String(line[start...])
            for (pattern, new) in [(#"(\S) {2,}(?=\S)"#, "$1 "), (#"(\S) +([,;:!?]|\.(?!\.))(?=\s|$)"#, "$1$2"), (#"([,;])(?=[A-Za-zÀ-ÿ])"#, "$1 ")] {
                body = body.replacingOccurrences(of: pattern, with: new, options: .regularExpression)
            }
            if let first = body.range(of: #"^[*_~]*[a-zà-ÿ]"#, options: .regularExpression) {
                let letter = body.index(before: first.upperBound)
                body.replaceSubrange(letter...letter, with: body[letter].uppercased())
            }
            return line[..<start] + body
        }.joined(separator: "\n")
    }

    /// Almeno tre parole.
    private static func isWorthAsking(_ text: String) -> Bool {
        text.split(whereSeparator: \.isWhitespace).filter { $0.range(of: "[A-Za-zÀ-ÿ]{2,}", options: .regularExpression) != nil }.count >= 3
    }

    /// Dove va il cursore dopo la correzione: nello stesso punto del testo.
    static func caret(_ caret: Int, from before: String, to after: String) -> Int {
        let old = Array(before.utf16), new = Array(after.utf16)
        if caret >= old.count { return new.count }
        let same = zip(old, new).prefix { $0 == $1 }.count
        return caret <= same ? caret : max(0, min(new.count, caret + new.count - old.count))
    }
}
