import SwiftUI

/// Descrizioni delle voci in «markdown leggero», lo STESSO formato del sito
/// (`src/lib/rich-text.ts`, di cui questo file segue le regole una per una):
/// **grassetto** *corsivo* __sottolineato__ ~~barrato~~, righe «- » e «1. » per
/// gli elenchi, `\` per i caratteri letterali. Nel database resta testo: sito,
/// PDF, Excel e iPhone lo leggono già.
enum RichText {
    struct Marks: OptionSet, Hashable {
        let rawValue: Int
        static let bold = Marks(rawValue: 1)
        static let italic = Marks(rawValue: 2)
        static let underline = Marks(rawValue: 4)
        static let strike = Marks(rawValue: 8)
    }

    struct Span: Equatable {
        var text: String
        var marks: Marks = []
    }

    struct Line: Equatable {
        enum Kind: Equatable { case plain, bullet, ordered(Int) }
        var kind: Kind = .plain
        var spans: [Span] = []
    }

    // MARK: Lettura

    static func lines(_ source: String) -> [Line] {
        renumbered(source.replacing("\r\n", with: "\n").components(separatedBy: "\n").map { raw in
            let (kind, prefix) = marker(of: raw)
            return Line(kind: kind, spans: inline(Array(raw.dropFirst(prefix))))
        })
    }

    /// Tipo di riga e quanti caratteri occupa il segno dell'elenco.
    static func marker(of line: String) -> (Line.Kind, prefix: Int) {
        if let match = line.prefixMatch(of: /\s*[-•]\s+/) { return (.bullet, match.output.count) }
        if let match = line.prefixMatch(of: /\s*(\d{1,3})\.\s+/) { return (.ordered(Int(match.output.1) ?? 1), match.output.0.count) }
        return (.plain, 0)
    }

    /// Come sul sito: conta il primo numero, gli altri seguono.
    static func renumbered(_ lines: [Line]) -> [Line] {
        var lines = lines
        for i in lines.indices.dropFirst() {
            if case .ordered(let previous) = lines[i - 1].kind, case .ordered = lines[i].kind { lines[i].kind = .ordered(previous + 1) }
        }
        return lines
    }

    private static let delimiters: [(token: [Character], mark: Marks)] = [
        (["*", "*"], .bold), (["_", "_"], .underline), (["~", "~"], .strike), (["*"], .italic),
    ]

    private static func starts(_ line: [Character], _ token: [Character], at index: Int) -> Bool {
        index + token.count <= line.count && Array(line[index..<index + token.count]) == token
    }

    private static func hasCloser(_ line: [Character], from: Int, _ token: [Character]) -> Bool {
        var i = from
        while i < line.count {
            if line[i] == "\\" { i += 2; continue }
            if starts(line, token, at: i) {
                if token == ["*"], i + 1 < line.count, line[i + 1] == "*" { i += 2; continue }
                return line[i - 1] != " "
            }
            i += 1
        }
        return false
    }

    static func inline(_ line: [Character]) -> [Span] {
        var spans: [Span] = []
        var active: Marks = []
        var buffer = ""
        func flush() {
            if !buffer.isEmpty { spans.append(Span(text: buffer, marks: active)) }
            buffer = ""
        }
        var i = 0
        scan: while i < line.count {
            if line[i] == "\\", i + 1 < line.count, "\\*_~".contains(line[i + 1]) {
                buffer.append(line[i + 1])
                i += 2
                continue
            }
            for (token, mark) in delimiters where starts(line, token, at: i) {
                let after = i + token.count
                if active.contains(mark) {
                    if token == ["*"], i > 0, line[i - 1] == " " { break }
                    flush()
                    active.remove(mark)
                } else {
                    // Mai seguita da spazio; «3*4» non è corsivo.
                    guard after < line.count, line[after] != " " else { break }
                    if token == ["*"], i > 0, line[i - 1].isASCII, line[i - 1].isNumber { break }
                    guard hasCloser(line, from: after + 1, token) else { break }
                    flush()
                    active.insert(mark)
                }
                i = after
                continue scan
            }
            buffer.append(line[i])
            i += 1
        }
        flush()
        return spans
    }

    // MARK: Scrittura

    static func source(_ lines: [Line]) -> String {
        var rows = renumbered(lines).map { line in
            switch line.kind {
            case .plain: serialize(line.spans)
            case .bullet: "- " + serialize(line.spans)
            case .ordered(let number): "\(number). " + serialize(line.spans)
            }
        }
        while rows.last == "" { rows.removeLast() }
        return rows.joined(separator: "\n")
    }

    private static func escape(_ text: String) -> String {
        text.replacing(/\\(?=[\\*_~])/, with: "\\\\")
            .replacing("*", with: "\\*")
            .replacing("__", with: "\\_\\_")
            .replacing("~~", with: "\\~\\~")
    }

    private static let order: [(Marks, String)] = [(.bold, "**"), (.italic, "*"), (.underline, "__"), (.strike, "~~")]

    /// Marcatori sempre annidati e mai attaccati agli spazi.
    private static func serialize(_ spans: [Span]) -> String {
        var out = ""
        var stack: [(mark: Marks, token: String)] = []
        func close(to count: Int) { while stack.count > count { out += stack.removeLast().token } }

        for span in spans where !span.text.isEmpty {
            guard !span.marks.isEmpty else {
                close(to: 0)
                out += escape(span.text)
                continue
            }
            let lead = String(span.text.prefix(while: \.isWhitespace))
            guard lead.count < span.text.count else {
                close(to: 0)
                out += span.text
                continue
            }
            let trail = String(span.text.reversed().prefix(while: \.isWhitespace).reversed())
            let core = String(span.text.dropFirst(lead.count).dropLast(trail.count))
            var keep = 0
            while keep < stack.count, span.marks.contains(stack[keep].mark) { keep += 1 }
            close(to: keep)
            if !lead.isEmpty { close(to: 0) }
            out += lead
            for (mark, token) in order where span.marks.contains(mark) && !stack.contains(where: { $0.mark == mark }) {
                stack.append((mark, token))
                out += token
            }
            out += escape(core)
            if !trail.isEmpty {
                close(to: 0)
                out += trail
            }
        }
        close(to: 0)
        return out
    }

    // MARK: Altri usi

    /// Senza segni: ricerche, copia, assistente.
    static func plain(_ source: String) -> String {
        lines(source).map { line in
            let text = line.spans.map(\.text).joined()
            return switch line.kind {
            case .plain: text
            case .bullet: "- " + text
            case .ordered(let number): "\(number). " + text
            }
        }
        .joined(separator: "\n")
    }

    /// Per il PDF di prova.
    static func attributed(_ source: String) -> AttributedString {
        var result = AttributedString()
        for (index, line) in lines(source).enumerated() {
            if index > 0 { result += AttributedString("\n") }
            switch line.kind {
            case .plain: break
            case .bullet: result += AttributedString("•  ")
            case .ordered(let number): result += AttributedString("\(number).  ")
            }
            for span in line.spans {
                var run = AttributedString(span.text)
                var intent: InlinePresentationIntent = []
                if span.marks.contains(.bold) { intent.insert(.stronglyEmphasized) }
                if span.marks.contains(.italic) { intent.insert(.emphasized) }
                if !intent.isEmpty { run.inlinePresentationIntent = intent }
                if span.marks.contains(.underline) { run.underlineStyle = .single }
                if span.marks.contains(.strike) { run.strikethroughStyle = .single }
                result += run
            }
        }
        return result
    }
}
