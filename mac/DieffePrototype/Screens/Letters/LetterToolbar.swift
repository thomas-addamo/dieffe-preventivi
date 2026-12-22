import SwiftUI

/// La barra di formattazione sopra il foglio, con gli stessi comandi di oggi.
/// Una fila se c'è posto, altrimenti due.
struct LetterToolbar: View {
    let formatter: LetterFormatter

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 0) { first; separator; second }.modifier(Bar(radius: 19))
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 0) { first }
                HStack(spacing: 0) { second }
            }
            .modifier(Bar(radius: 22))
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Formattazione")
    }

    private struct Bar: ViewModifier {
        let radius: CGFloat
        func body(content: Content) -> some View {
            content
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .glassEffect(.regular, in: .rect(cornerRadius: radius))
        }
    }

    @ViewBuilder
    private var first: some View {
        button("Annulla", "arrow.uturn.backward", "⌘Z") { formatter.undo() }.disabled(!formatter.canUndo)
        button("Ripristina", "arrow.uturn.forward", "⇧⌘Z") { formatter.redo() }.disabled(!formatter.canRedo)
        separator
        menu("Stile del paragrafo", formatter.paragraph.kind.label, width: 116) {
            Picker("Stile", selection: Binding { formatter.paragraph.kind.isHeading ? formatter.paragraph.kind : .text } set: { formatter.setKind($0) }) {
                ForEach([LetterDoc.Kind.text, .title, .subtitle, .heading], id: \.self) { Text($0.label).tag($0) }
            }
        }
        menu("Carattere", formatter.style.family.label, width: 98) {
            Picker("Carattere", selection: Binding { formatter.style.family } set: { family in formatter.setStyle { $0.family = family } }) {
                ForEach(LetterDoc.Family.allCases, id: \.self) { Text($0.label).tag($0) }
            }
        }
        separator
        button("Più piccolo", "minus") { formatter.step(-1) }.disabled(formatter.size <= LetterDoc.sizes[0])
        menu("Dimensione", "\(Int(formatter.size))", width: 54) {
            Picker("Dimensione", selection: Binding { formatter.size } set: { size in formatter.setStyle { $0.size = size } }) {
                ForEach(LetterDoc.sizes, id: \.self) { Text("\(Int($0))").tag($0) }
            }
        }
        button("Più grande", "plus") { formatter.step(1) }.disabled(formatter.size >= LetterDoc.sizes.last!)
    }

    @ViewBuilder
    private var second: some View {
        button("Grassetto", "bold", "⌘B", isOn: formatter.style.bold) { formatter.toggle(\.bold) }
        button("Corsivo", "italic", "⌘I", isOn: formatter.style.italic) { formatter.toggle(\.italic) }
        button("Sottolineato", "underline", "⌘U", isOn: formatter.style.underline) { formatter.toggle(\.underline) }
        button("Barrato", "strikethrough", "⇧⌘X", isOn: formatter.style.strike) { formatter.toggle(\.strike) }
        ColorButton(title: "Colore del testo", symbol: "paintpalette", colors: LetterDoc.colors, none: "Colore normale", selected: formatter.style.color) { color in
            formatter.setStyle { $0.color = color }
        }
        ColorButton(title: "Evidenziatore", symbol: "highlighter", colors: LetterDoc.highlights, none: "Nessuna evidenziazione", selected: formatter.style.highlight) { color in
            formatter.setStyle { $0.highlight = color }
        }
        separator
        Menu {
            Picker("Allineamento", selection: Binding { formatter.paragraph.align } set: { align in formatter.setParagraph { $0.align = align } }) {
                ForEach(LetterDoc.Align.allCases, id: \.self) { Label($0.label, systemImage: $0.symbol).tag($0) }
            }
            .pickerStyle(.inline)
            .labelsHidden()
        } label: {
            Label("Allineamento", systemImage: formatter.paragraph.align.symbol)
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .buttonStyle(FormatButtonStyle(isOn: false))
        .fixedSize()
        .help("Allineamento: \(formatter.paragraph.align.label.lowercased())")
        button("Elenco puntato", "list.bullet", "⇧⌘8", isOn: formatter.paragraph.kind == .bullet) { formatter.toggle(.bullet) }
        button("Elenco numerato", "list.number", "⇧⌘7", isOn: formatter.paragraph.kind == .ordered) { formatter.toggle(.ordered) }
        button("Citazione", "text.quote", isOn: formatter.paragraph.kind == .quote) { formatter.toggle(.quote) }
        button("Linea di divisione", "square.split.1x2") { formatter.addDivider() }
        separator
        button("Rimuovi formattazione", "eraser") { formatter.clear() }
    }

    private var separator: some View {
        Rectangle().fill(Theme.hairline).frame(width: 1, height: 16).padding(.horizontal, 6)
    }

    private func button(_ title: String, _ symbol: String, _ keys: String? = nil, isOn: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) { Label(title, systemImage: symbol) }
            .buttonStyle(FormatButtonStyle(isOn: isOn))
            .help(keys.map { "\(title) (\($0))" } ?? title)
            .accessibilityAddTraits(isOn ? .isSelected : [])
            .focusable(false)
    }

    private func menu(_ title: String, _ value: String, width: CGFloat, @ViewBuilder _ options: () -> some View) -> some View {
        Menu {
            options().pickerStyle(.inline).labelsHidden()
        } label: {
            HStack(spacing: 4) {
                Text(value).font(.df(.callout).weight(.medium)).monospacedDigit().lineLimit(1)
                Spacer(minLength: 0)
                Image(systemName: "chevron.down").font(.system(size: 9, weight: .bold)).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 8)
            .frame(width: width, height: 28)
            .contentShape(.capsule)
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .buttonStyle(HoverCapsuleStyle())
        .help(title)
        .accessibilityLabel("\(title): \(value)")
    }
}

private struct HoverCapsuleStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { StyleBody(configuration: configuration) }

    private struct StyleBody: View {
        @State private var hovering = false
        let configuration: Configuration
        var body: some View {
            configuration.label
                .background(.primary.opacity(configuration.isPressed ? 0.14 : hovering ? 0.08 : 0), in: .capsule)
                .onHover { hovering = $0 }
        }
    }
}

/// Un colore dalla tavolozza di oggi, in una tendina.
private struct ColorButton: View {
    let title: String
    let symbol: String
    let colors: [UInt32]
    let none: String
    let selected: UInt32?
    let pick: (UInt32?) -> Void
    @State private var isOpen = false

    var body: some View {
        Button { isOpen = true } label: {
            Label(title, systemImage: symbol)
        }
        .buttonStyle(FormatButtonStyle(isOn: false))
        .overlay(alignment: .bottom) {
            if let selected { Capsule().fill(Color(hex: selected)).frame(width: 14, height: 3).offset(y: 1).allowsHitTesting(false) }
        }
        .help(title)
        .focusable(false)
        .roundPopover(isPresented: $isOpen) {
            VStack(alignment: .leading, spacing: 12) {
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(28), spacing: 8), count: 5), alignment: .leading, spacing: 8) {
                    ForEach(colors, id: \.self) { color in
                        Button { choose(color) } label: {
                            Circle().fill(Color(hex: color))
                                .overlay(Circle().strokeBorder(.primary.opacity(0.15), lineWidth: 1))
                                .overlay { if color == selected { Circle().stroke(Color.accentColor, lineWidth: 2).padding(-3) } }
                                .frame(width: 26, height: 26)
                                .contentShape(.circle)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Colore \(colors.firstIndex(of: color)! + 1)")
                    }
                }
                Button(none) { choose(nil) }.buttonStyle(.glass)
            }
            .padding(16)
        }
    }

    private func choose(_ color: UInt32?) {
        isOpen = false
        pick(color)
    }
}
