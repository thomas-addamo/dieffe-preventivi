import SwiftUI
import UIKit

/// Font dell'app (DF-021): Dieffe Sans = Host Grotesk rinominato, Dieffe Serif =
/// Crimson Pro rinominato, SIL OFL 1.1 (licenza in Resources/Fonts/OFL.txt).
/// Dieffe Sans per tutto il testo, cifre comprese; Dieffe Serif solo per i titoli
/// (decisione di Thomas del 2026-12-12: le cifre restano in Sans). Seguono Dynamic Type come i font di sistema.
enum DieffeFont {
    static let sans = "Dieffe Sans"
    static let serif = "Dieffe Serif"

    /// Corpo di ogni stile di testo alla dimensione «Grande» di Dynamic Type.
    /// I testi piccoli sono 1 punto più grandi di quelli di sistema: Dieffe Sans
    /// ha la x più bassa di SF e senza questo aiuto si legge male (2026-12-12).
    static func size(_ style: Font.TextStyle) -> CGFloat {
        switch style {
        case .largeTitle: 34
        case .title: 28
        case .title2: 22
        case .title3: 20
        case .headline, .body: 17
        case .callout: 16.5
        case .subheadline: 16
        case .footnote: 14
        case .caption: 13
        case .caption2: 12
        @unknown default: 17
        }
    }

    /// Barre di navigazione: titolo grande in Dieffe Serif, titolo piccolo in Dieffe Sans.
    static func applyAppearance() {
        UIFont.useDieffeForSystemText()
        let large = UIFontMetrics(forTextStyle: .largeTitle)
            .scaledFont(for: UIFont(name: "DieffeSerif-Medium", size: 36) ?? .preferredFont(forTextStyle: .largeTitle))
        let inline = UIFontMetrics(forTextStyle: .headline)
            .scaledFont(for: UIFont(name: "DieffeSans-SemiBold", size: 17) ?? .preferredFont(forTextStyle: .headline))
        // Su iOS 26 le barre leggono solo UINavigationBarAppearance: sfondo
        // trasparente come quello di sistema (il vetro lo fa la barra stessa).
        let appearance = UINavigationBarAppearance()
        appearance.configureWithTransparentBackground()
        appearance.largeTitleTextAttributes = [.font: large]
        appearance.titleTextAttributes = [.font: inline]
        let bar = UINavigationBar.appearance()
        bar.standardAppearance = appearance
        bar.scrollEdgeAppearance = appearance
        bar.compactAppearance = appearance
        bar.largeTitleTextAttributes = [.font: large]
        bar.titleTextAttributes = [.font: inline]
    }
}

extension Font {
    /// Dieffe Sans nello stile di testo indicato (al posto di `.body`, `.caption`…).
    static func df(_ style: Font.TextStyle) -> Font {
        let font = Font.custom(DieffeFont.sans, size: DieffeFont.size(style), relativeTo: style)
        return style == .headline ? font.weight(.semibold) : font
    }

    /// Dieffe Sans a una dimensione fissa che segue Dynamic Type.
    static func df(size: CGFloat, weight: Font.Weight = .regular, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom(DieffeFont.sans, size: size, relativeTo: style).weight(weight)
    }

    /// Dieffe Serif: solo titoli.
    static func dfSerif(_ style: Font.TextStyle) -> Font {
        .custom(DieffeFont.serif, size: DieffeFont.size(style), relativeTo: style).weight(.medium)
    }

    /// Dieffe Serif a una dimensione fissa che segue comunque Dynamic Type.
    static func dfSerif(size: CGFloat, relativeTo style: Font.TextStyle = .largeTitle) -> Font {
        .custom(DieffeFont.serif, size: size, relativeTo: style).weight(.medium)
    }
}

extension View {
    /// Titolo della pagina: nella barra resta il titolo di sistema (indietro,
    /// titolo piccolo scorrendo), quello grande è in Dieffe Serif.
    /// Su iOS 26 le barre di SwiftUI ignorano il font di UINavigationBarAppearance.
    func dieffeTitle(_ title: String) -> some View {
        navigationTitle(title)
            .toolbar {
                ToolbarItem(placement: .largeTitle) {
                    Text(title)
                        .font(.dfSerif(size: 38, relativeTo: .largeTitle))
                        .lineLimit(2)
                        .padding(.top, 12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityAddTraits(.isHeader)
                }
            }
    }
}

extension View {
    /// Titolo piccolo (schede, tendine e pagine con il titolo in linea) in
    /// Dieffe Sans. Al posto di `.dieffeTitle(_:)` + `.navigationBarTitleDisplayMode(.inline)`:
    /// il titolo grande in Serif lì non serve e lasciava uno spazio vuoto in alto.
    func dieffeInlineTitle(_ title: String, subtitle: String? = nil) -> some View {
        navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    DieffeBarTitle(title: title, subtitle: subtitle, alignment: .center)
                }
            }
    }
}

struct DieffeBarTitle: View {
    let title: String
    let subtitle: String?
    let alignment: HorizontalAlignment

    var body: some View {
        VStack(alignment: alignment, spacing: 0) {
            Text(title)
                .font(.df(.headline))
                .minimumScaleFactor(0.85)
            if let subtitle, !subtitle.isEmpty {
                Text(subtitle)
                    .font(.df(.caption))
                    .foregroundStyle(.secondary)
            }
        }
        .lineLimit(1)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// Menu a tendina, avvisi e controlli di UIKit: iOS non permette di dare un
/// font ai menu di SwiftUI, ma li disegna con `UIFont.preferredFont`. Qui quel
/// metodo restituisce Dieffe Sans della stessa misura e dello stesso peso.
extension UIFont {
    static func useDieffeForSystemText() {
        swap(#selector(UIFont.preferredFont(forTextStyle:compatibleWith:)),
             #selector(UIFont.df_preferredFont(forTextStyle:compatibleWith:)))
        swap(#selector(UIFont.preferredFont(forTextStyle:)),
             #selector(UIFont.df_preferredFont(forTextStyle:)))
    }

    private static func swap(_ a: Selector, _ b: Selector) {
        guard let m1 = class_getClassMethod(UIFont.self, a),
              let m2 = class_getClassMethod(UIFont.self, b) else { return }
        method_exchangeImplementations(m1, m2)
    }

    @objc private class func df_preferredFont(forTextStyle style: UIFont.TextStyle,
                                              compatibleWith traits: UITraitCollection?) -> UIFont {
        dieffe(from: df_preferredFont(forTextStyle: style, compatibleWith: traits))
    }

    @objc private class func df_preferredFont(forTextStyle style: UIFont.TextStyle) -> UIFont {
        dieffe(from: df_preferredFont(forTextStyle: style))
    }

    private static func dieffe(from system: UIFont) -> UIFont {
        let weight = (system.fontDescriptor.object(forKey: .traits) as? [UIFontDescriptor.TraitKey: Any])?[.weight] as? CGFloat ?? 0
        let bold = system.fontDescriptor.symbolicTraits.contains(.traitBold)
        let name = bold || weight >= 0.3 ? "DieffeSans-SemiBold"
            : weight >= 0.2 ? "DieffeSans-Medium" : "DieffeSans-Regular"
        return UIFont(name: name, size: system.pointSize) ?? system
    }
}

/// Campo per importi e quantità che si lascia scrivere e cancellare liberamente.
/// Con `TextField(value:format:)` il numero veniva riformattato a ogni tasto
/// (non si riusciva a svuotarlo). Qui si scrive testo: il valore si aggiorna
/// quando il testo è un numero valido, vuoto vale 0, e la formattazione
/// italiana torna solo quando si esce dal campo.
struct DecimalField: View {
    let placeholder: String
    @Binding var value: Double
    var fractionDigits: Int = 2
    var suffix: String? = nil

    @State private var text = ""
    @FocusState private var focused: Bool

    private func formatter(editing: Bool, digits: Int) -> NumberFormatter {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "it_IT")
        f.numberStyle = .decimal
        f.usesGroupingSeparator = !editing
        f.minimumGroupingDigits = 1  // 5.000 e non 5000, come nel resto dell'app
        f.minimumFractionDigits = editing || !currency ? 0 : 2
        f.maximumFractionDigits = digits
        return f
    }

    /// Importi in euro: due decimali sempre (5.000,00); quantità e sconti senza zeri inutili.
    private var currency: Bool { suffix == "€" }

    static func parse(_ text: String) -> Double? {
        var t = text.replacingOccurrences(of: "€", with: "")
            .replacingOccurrences(of: "%", with: "")
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "\u{00a0}", with: "")
        guard !t.isEmpty else { return nil }
        // "1.250,50" → 1250.50; "12.5" (tastiera con il punto) → 12.5
        if t.contains(",") {
            t = t.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".")
        } else if t.filter({ $0 == "." }).count > 1 {
            t = t.replacingOccurrences(of: ".", with: "")
        }
        return Double(t)
    }

    private func display(_ v: Double, editing: Bool) -> String {
        if editing && v == 0 { return "" }
        return formatter(editing: editing, digits: fractionDigits).string(from: NSNumber(value: v)) ?? ""
    }

    var body: some View {
        HStack(spacing: 4) {
            TextField(placeholder, text: $text)
                .keyboardType(.decimalPad)
                .focused($focused)
                .monospacedDigit()
            if let suffix {
                Text(suffix).foregroundStyle(.secondary)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { focused = true }
        .onAppear { text = display(value, editing: false) }
        .onChange(of: text) { _, newText in
            guard focused else { return }
            if newText.trimmingCharacters(in: .whitespaces).isEmpty {
                if value != 0 { value = 0 }
            } else if let v = Self.parse(newText), v != value {
                value = v
            }
        }
        .onChange(of: focused) { _, isFocused in
            text = display(value, editing: isFocused)
        }
        .onChange(of: value) { _, v in
            if !focused { text = display(v, editing: false) }
        }
    }
}
