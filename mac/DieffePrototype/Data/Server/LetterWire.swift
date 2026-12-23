import Foundation

// Le comunicazioni sul server. Il testo è nel formato dell'editor del sito (Tiptap):
// un albero di nodi. Qui diventa un elenco di paragrafi e, salvando, torna un albero.

extension DataStore {
    func loadedLetters() async throws -> [LetterRecord] {
        let data = try await Server.shared.data("/api/communications")
        let rows = try JSONSerialization.jsonObject(with: data) as? [[String: Any]] ?? []
        return rows.compactMap(LetterRecord.init)
    }
}

extension LetterRecord {
    init?(_ row: [String: Any]) {
        guard let id = row["id"] as? String, let code = row["code"] as? String else { return nil }
        var draft = LetterDraft()
        draft.subject = row["subject"] as? String ?? ""
        draft.body = LetterDoc(node: row["body"] as? [String: Any] ?? [:])
        draft.place = row["place"] as? String ?? ""
        draft.day = ServerDate.calendarDay(row["documentDate"] as? String)
        draft.signatory = row["signatory"] as? String ?? ""
        draft.hasStamp = row["includeStamp"] as? Bool ?? true
        draft.recipients = (row["recipients"] as? [[String: Any]] ?? []).map { item in
            var recipient = LetterRecipient(RecipientKind(rawValue: item["kind"] as? String ?? "") ?? .altro, name: item["name"] as? String ?? "",
                                            address: item["address"] as? String ?? "", email: item["email"] as? String ?? "")
            recipient.salutation = item["salutation"] as? String ?? recipient.salutation
            recipient.clientID = item["clientId"] as? String
            return recipient
        }
        self.init(id: id, code: code, createdAt: ServerDate.parse(row["createdAt"] as? String) ?? .now, draft: draft)
    }
}

extension LetterDraft {
    var json: JSON {
        ["subject": subject, "body": body.node, "place": place.trimmed, "documentDate": day.map(ServerDate.text), "includeStamp": hasStamp,
         "signatory": signatory.trimmed,
         "recipients": recipients.map { item in
             ["kind": item.kind.rawValue, "salutation": item.salutation, "name": item.name, "address": item.address, "email": item.email,
              "clientId": item.clientID ?? NSNull()] as [String: Any]
         }]
    }
}

extension LetterDoc {
    typealias Node = [String: Any]

    // MARK: Dal server

    init(node: Node) {
        var blocks: [Block] = []
        Self.read(node["content"] as? [Node] ?? [], kind: nil, level: 0, into: &blocks)
        self.init(blocks: blocks.isEmpty ? [Block()] : blocks)
    }

    /// `kind`: l'elenco o la citazione in cui ci si trova.
    private static func read(_ nodes: [Node], kind: Kind?, level: Int, into blocks: inout [Block]) {
        for node in nodes {
            let attributes = node["attrs"] as? Node ?? [:], children = node["content"] as? [Node] ?? []
            let align = (attributes["textAlign"] as? String).flatMap(Align.init) ?? .left
            switch node["type"] as? String {
            case "paragraph":
                blocks.append(Block(paragraph: .init(kind: kind ?? .text, align: align, level: level), spans: spans(children)))
            case "heading":
                let heading: Kind = switch (attributes["level"] as? NSNumber)?.intValue ?? 2 {
                case 1: .title
                case 2: .subtitle
                default: .heading
                }
                blocks.append(Block(paragraph: .init(kind: heading, align: align), spans: spans(children)))
            case "bulletList", "orderedList":
                let list: Kind = node["type"] as? String == "bulletList" ? .bullet : .ordered
                // Un elenco dentro un altro rientra di uno.
                let depth = kind?.isList == true ? level + 1 : 0
                for item in children { read(item["content"] as? [Node] ?? [], kind: list, level: depth, into: &blocks) }
            case "blockquote": read(children, kind: .quote, level: 0, into: &blocks)
            case "horizontalRule": blocks.append(Block(paragraph: .init(kind: .divider)))
            default: read(children, kind: kind, level: level, into: &blocks)
            }
        }
    }

    private static func spans(_ nodes: [Node]) -> [Span] {
        var spans: [Span] = []
        for node in nodes {
            // Un a capo dentro il paragrafo (⇧Invio).
            let text = node["type"] as? String == "hardBreak" ? "\u{2028}" : node["text"] as? String ?? ""
            guard !text.isEmpty else { continue }
            var style = Style()
            for mark in node["marks"] as? [Node] ?? [] {
                let attributes = mark["attrs"] as? Node ?? [:]
                switch mark["type"] as? String {
                case "bold": style.bold = true
                case "italic": style.italic = true
                case "underline": style.underline = true
                case "strike": style.strike = true
                case "highlight": style.highlight = color(attributes["color"]) ?? 0xFEF08A
                case "textStyle":
                    style.size = size(attributes["fontSize"])
                    let family = (attributes["fontFamily"] as? String ?? "").lowercased()
                    style.family = family.contains("times") ? .serif : family.contains("courier") ? .mono : .sans
                    style.color = color(attributes["color"])
                    if let fill = color(attributes["backgroundColor"]) { style.highlight = fill }
                default: break
                }
            }
            if let last = spans.last, last.style == style { spans[spans.count - 1].text += text } else { spans.append(Span(text: text, style: style)) }
        }
        return spans
    }

    /// «14pt», «14px» o 14.
    private static func size(_ value: Any?) -> Double? {
        if let number = value as? NSNumber { return number.doubleValue }
        guard let text = value as? String, let number = Double(text.filter { $0.isNumber || $0 == "." }), number > 0 else { return nil }
        return text.hasSuffix("px") ? number * 0.75 : number
    }

    /// «#1e40af», «#abc» o «rgb(30, 64, 175)» (così arriva quello incollato).
    private static func color(_ value: Any?) -> UInt32? {
        guard let text = (value as? String)?.trimmingCharacters(in: .whitespaces) else { return nil }
        if text.hasPrefix("#") {
            var hex = String(text.dropFirst())
            if hex.count == 3 { hex = hex.map { "\($0)\($0)" }.joined() }
            return UInt32(hex.prefix(6), radix: 16)
        }
        let parts = text.split { !$0.isNumber && $0 != "." }.compactMap { Double($0) }
        guard text.hasPrefix("rgb"), parts.count >= 3 else { return nil }
        return parts.prefix(3).reduce(0) { $0 << 8 | UInt32(min(255, max(0, $1))) }
    }

    // MARK: Per il server

    var node: Node { ["type": "doc", "content": Self.nodes(blocks[...])] }

    private static func nodes(_ blocks: ArraySlice<Block>) -> [Node] {
        var nodes: [Node] = [], rest = blocks
        while let block = rest.first {
            let kind = block.paragraph.kind
            switch kind {
            case .text, .title, .subtitle, .heading:
                nodes.append(paragraph(block))
                rest = rest.dropFirst()
            case .divider:
                nodes.append(["type": "horizontalRule"])
                rest = rest.dropFirst()
            case .quote:
                let quote = rest.prefix { $0.paragraph.kind == .quote }
                nodes.append(["type": "blockquote", "content": quote.map(paragraph)])
                rest = rest.dropFirst(quote.count)
            case .bullet, .ordered:
                let level = block.paragraph.level
                let run = rest.prefix { item in
                    item.paragraph.kind.isList && (item.paragraph.level > level || (item.paragraph.level == level && item.paragraph.kind == kind))
                }
                nodes.append(["type": kind == .bullet ? "bulletList" : "orderedList", "content": items(run, level: level)])
                rest = rest.dropFirst(run.count)
            }
        }
        return nodes
    }

    /// Ogni voce si porta dentro quelle rientrate che la seguono.
    private static func items(_ blocks: ArraySlice<Block>, level: Int) -> [Node] {
        var items: [Node] = [], rest = blocks
        while let block = rest.first {
            rest = rest.dropFirst()
            let inner = rest.prefix { $0.paragraph.level > level }
            rest = rest.dropFirst(inner.count)
            items.append(["type": "listItem", "content": [paragraph(block)] + nodes(inner)])
        }
        return items
    }

    private static func paragraph(_ block: Block) -> Node {
        var node: Node = ["type": "paragraph"], attributes: Node = [:]
        switch block.paragraph.kind {
        case .title: attributes["level"] = 1
        case .subtitle: attributes["level"] = 2
        case .heading: attributes["level"] = 3
        default: break
        }
        if !attributes.isEmpty { node["type"] = "heading" }
        if block.paragraph.align != .left { attributes["textAlign"] = block.paragraph.align.rawValue }
        if !attributes.isEmpty { node["attrs"] = attributes }
        let content = block.spans.flatMap(inline)
        if !content.isEmpty { node["content"] = content }
        return node
    }

    private static func inline(_ span: Span) -> [Node] {
        var marks: [Node] = [], text: Node = [:]
        let style = span.style
        if style.bold { marks.append(["type": "bold"]) }
        if style.italic { marks.append(["type": "italic"]) }
        if style.underline { marks.append(["type": "underline"]) }
        if style.strike { marks.append(["type": "strike"]) }
        if let fill = style.highlight { marks.append(["type": "highlight", "attrs": ["color": hex(fill)]]) }
        if let size = style.size { text["fontSize"] = "\(size.formatted(.number.grouping(.never).locale(Locale(identifier: "en_US"))))pt" }
        if style.family != .sans { text["fontFamily"] = style.family == .serif ? "Times" : "Courier" }
        if let color = style.color { text["color"] = hex(color) }
        if !text.isEmpty { marks.append(["type": "textStyle", "attrs": text]) }
        var nodes: [Node] = []
        for (index, line) in span.text.split(separator: "\u{2028}", omittingEmptySubsequences: false).enumerated() {
            if index > 0 { nodes.append(["type": "hardBreak"]) }
            guard !line.isEmpty else { continue }
            var node: Node = ["type": "text", "text": String(line)]
            if !marks.isEmpty { node["marks"] = marks }
            nodes.append(node)
        }
        return nodes
    }

    private static func hex(_ color: UInt32) -> String { String(format: "#%06x", color) }
}
