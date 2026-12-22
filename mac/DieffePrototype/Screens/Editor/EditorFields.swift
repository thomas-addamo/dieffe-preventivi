import SwiftUI

typealias EditorFocus = FocusState<EditorField?>.Binding

/// Misure della tabella delle voci: intestazioni, campi e totali leggono da
/// qui, così le colonne sono allineate per costruzione.
struct EditorMetrics: Equatable {
    /// Cambiano a scatti, non a ogni punto di larghezza: mentre si ridimensiona o
    /// si apre un pannello le righe si allargano senza essere ridisegnate.
    let margin: CGFloat
    /// Stessa regola del sito: da 1024 pt in su la voce sta su una riga sola,
    /// sotto la descrizione sta sopra e i numeri vanno a capo, in colonna.
    let oneLine: Bool
    /// Finestra piccola con barra e pannello aperti.
    let tight: Bool
    /// I quattro riquadri dell'intestazione in fila, se c'è posto.
    let fourAcross: Bool
    /// La barretta di formattazione sta a sinistra dei numeri.
    private(set) var formatBarFits = false

    init(pageWidth: CGFloat = 850) {
        margin = pageWidth < 640 ? 16 : Theme.pageMargin
        let width = min(pageWidth, 1400) - margin * 2
        oneLine = width >= 1024
        tight = width < 620
        fourAcross = width >= 820
        formatBarFits = width - edge * 2 - number - gap * 6 - numbersWidth >= FormatBar.width
    }

    let edge: CGFloat = 14
    let gap: CGFloat = 6
    let rowHeight: CGFloat = 30
    /// Spazio tra il bordo di un campo e il suo testo.
    static let inset: CGFloat = 8

    let number: CGFloat = 48
    var unit: CGFloat { tight ? 92 : 108 }
    var quantity: CGFloat { tight ? 64 : 80 }
    var price: CGFloat { tight ? 80 : 100 }
    var discount: CGFloat { tight ? 52 : 64 }
    var total: CGFloat { tight ? 100 : 118 }
    let actions: CGFloat = 138
    var numbersWidth: CGFloat { unit + quantity + price + discount + total }
    /// Dove comincia la descrizione (e il titolo della sezione).
    var textLeading: CGFloat { edge + number + gap }
}

// MARK: - Riquadro di un campo

/// Il campo che si modifica sul posto: fermo è quasi invisibile, al passaggio
/// del puntatore si capisce che si può scrivere, in modifica ha il bordo blu.
struct FieldBox: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hovering = false
    let isFocused: Bool
    let isReadOnly: Bool
    /// `true`: niente fondo da fermo (titoli e descrizioni); `false`: un velo grigio (numeri).
    var quiet = true
    var horizontal: CGFloat = EditorMetrics.inset
    var vertical: CGFloat = 5

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, horizontal)
            .padding(.vertical, vertical)
            .background {
                RoundedRectangle(cornerRadius: 7)
                    .fill(isFocused ? AnyShapeStyle(Color(nsColor: .textBackgroundColor)) : AnyShapeStyle(.primary.opacity(fill)))
            }
            .overlay {
                if isFocused { RoundedRectangle(cornerRadius: 7).strokeBorder(Color.accentColor, lineWidth: 1.5) }
            }
            .contentShape(.rect(cornerRadius: 7))
            .calmHover($hovering)
            .animation(Motion.resolve(Motion.snappy, reduceMotion: reduceMotion), value: isFocused)
            .animation(Motion.resolve(Motion.snappy, reduceMotion: reduceMotion), value: hovering)
    }

    private var fill: Double {
        if isReadOnly { return 0 }
        if hovering { return 0.075 }
        return quiet ? 0 : 0.045
    }
}

// MARK: - Testo

/// Testo che si modifica sul posto e cresce con le righe. Bloccato, diventa
/// testo normale nella stessa identica posizione.
struct InlineTextField: View {
    let label: String
    let placeholder: String
    @Binding var text: String
    let field: EditorField
    let focus: EditorFocus
    let isReadOnly: Bool
    var multiline = false
    /// Invio va a capo (note); altrimenti va a capo con ⇧Invio e Invio conferma.
    var returnBreaksLine = false
    var quiet = true
    var horizontal: CGFloat = EditorMetrics.inset
    var vertical: CGFloat = 5
    var onSubmit: () -> Void = {}

    var body: some View {
        Group {
            if isReadOnly {
                // Niente `accessibilityLabel` su un testo selezionabile: in macOS 27.2
                // manda l'accessibilità in ricorsione infinita e l'app si chiude.
                Text(text.isEmpty ? " " : text)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                TextField(label, text: $text, prompt: Text(placeholder), axis: multiline ? .vertical : .horizontal)
                    .textFieldStyle(.plain)
                    .labelsHidden()
                    .accessibilityLabel(label)
                    .focused(focus, equals: field)
                    .onSubmit(onSubmit)
                    .breaksLineOnShiftReturn(isOn: multiline, always: returnBreaksLine)
            }
        }
        .modifier(FieldBox(isFocused: focus.wrappedValue == field, isReadOnly: isReadOnly, quiet: quiet,
                           horizontal: horizontal, vertical: vertical))
    }
}

extension View {
    /// ⇧Invio va a capo (o sempre Invio, nelle note); altrimenti Invio conferma.
    func breaksLineOnShiftReturn(isOn: Bool = true, always: Bool = false) -> some View {
        onKeyPress(.return, phases: .down) { press in
            guard isOn, always || press.modifiers.contains(.shift) else { return .ignored }
            // Il comando di sistema per andare a capo dentro un campo.
            NSApp.sendAction(#selector(NSResponder.insertNewlineIgnoringFieldEditor(_:)), to: nil, from: nil)
            return .handled
        }
    }
}

// MARK: - Numeri

/// Numero all'italiana: «1.500», «62,50». I totali cambiano mentre si scrive.
struct NumberField: View {
    let label: String
    @Binding var value: Double
    let field: EditorField
    let focus: EditorFocus
    let isReadOnly: Bool
    var range: ClosedRange<Double> = 0...9_999_999
    var onSubmit: () -> Void = {}
    @State private var text = ""

    private var isFocused: Bool { focus.wrappedValue == field }

    var body: some View {
        Group {
            if isReadOnly {
                Text(ItalianNumber.string(value))
                    .frame(maxWidth: .infinity, alignment: .trailing)
            } else {
                TextField(label, text: $text)
                    .textFieldStyle(.plain)
                    .labelsHidden()
                    .multilineTextAlignment(.trailing)
                    .focused(focus, equals: field)
                    .onSubmit(onSubmit)
            }
        }
        .monospacedDigit()
        .lineLimit(1)
        .modifier(FieldBox(isFocused: isFocused, isReadOnly: isReadOnly, quiet: false))
        .accessibilityLabel(label)
        .onAppear { text = ItalianNumber.string(value) }
        .onChange(of: text) {
            guard isFocused, let number = ItalianNumber.parse(text) else { return }
            let clamped = min(max(number, range.lowerBound), range.upperBound)
            if clamped != value { value = clamped }
        }
        .onChange(of: value) {
            // Cambiato da fuori (Annulla, listino, assistente), non da chi scrive.
            if !isFocused || ItalianNumber.parse(text) != value { text = ItalianNumber.string(value) }
        }
        .onChange(of: isFocused) { if !isFocused { text = ItalianNumber.string(value) } }
    }
}

enum ItalianNumber {
    static func string(_ value: Double) -> String {
        let whole = value.rounded() == value
        return value.formatted(.number.precision(.fractionLength(whole ? 0 : 2)).locale(Format.numbers))
    }

    /// Accetta «1.500», «1500», «62,5» e anche «62.5» (il punto del tastierino).
    /// Campo vuoto = zero; testo che non è un numero = nessun cambiamento.
    static func parse(_ text: String) -> Double? {
        var clean = text.filter { !$0.isWhitespace && $0 != "€" && $0 != "%" }
        if clean.isEmpty { return 0 }
        if clean.contains(",") {
            clean = clean.replacing(".", with: "").replacing(",", with: ".")
        } else {
            let parts = clean.split(separator: ".", omittingEmptySubsequences: false)
            let thousands = parts.count > 1 && parts.dropFirst().allSatisfy { $0.count == 3 } && parts[0] != "0"
            if thousands { clean = parts.joined() }
        }
        guard clean.allSatisfy({ $0.isASCII && ($0.isNumber || $0 == ".") }) else { return nil }
        return Double(clean)
    }
}

// MARK: - Pezzi comuni

/// Euro che scorrono quando cambiano, cifre tutte larghe uguali.
struct Money: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let value: Double
    init(_ value: Double) { self.value = value }

    var body: some View {
        Text(Format.currency(value))
            .monospacedDigit()
            .lineLimit(1)
            .contentTransition(reduceMotion ? .opacity : .numericText(value: value))
            .animation(Motion.resolve(Motion.number, reduceMotion: reduceMotion), value: value)
    }
}

/// Pulsante di sola icona dentro il contenuto (voci, sezioni): 26 × 26, un velo al passaggio.
struct RowIconButtonStyle: ButtonStyle {
    var tint: Color = .secondary

    func makeBody(configuration: Configuration) -> some View { StyleBody(configuration: configuration, tint: tint) }

    private struct StyleBody: View {
        @Environment(\.isEnabled) private var isEnabled
        @State private var hovering = false
        let configuration: Configuration
        let tint: Color

        var body: some View {
            configuration.label
                .labelStyle(.iconOnly)
                .font(.system(size: 13.5))
                .foregroundStyle(hovering && tint == .secondary ? Color.primary : tint)
                .frame(width: 26, height: 26)
                .background(.primary.opacity(configuration.isPressed ? 0.14 : hovering ? 0.08 : 0), in: .rect(cornerRadius: 7))
                .contentShape(.rect)
                .opacity(isEnabled ? 1 : 0.35)
                .onHover { hovering = $0 }
        }
    }
}

/// Etichetta piccola: «Opzionale», «A corpo», «Extra».
struct TagLabel: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text)
            .font(.df(.caption).weight(.semibold))
            .foregroundStyle(color)
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(color.opacity(0.14), in: .capsule)
            .fixedSize()
    }
}
