import SwiftUI

/// Caratteri dell'app Mac.
///
/// Decisione di Thomas del 2026-12-21: **tutto il testo in SF Pro**, il
/// carattere del Mac, in corpi un po' più grandi di quelli di sistema (Dieffe
/// Sans, cioè Host Grotesk, sembrava schiacciato e piccolo, e il grassetto
/// rendeva i testi poco leggibili). **Dieffe Serif** (Crimson Pro) resta solo
/// per i titoli grandi, come sul sito e sull'iPhone.
///
/// I nomi `.df` e `.dfSerif` restano quelli dell'iPhone (`ios/Dieffe/Native/DieffeFont.swift`),
/// così il codice delle schermate si può confrontare riga per riga.
enum DieffeFont {
    static let serif = "Dieffe Serif"

    /// Circa 1,5–2 punti sopra il testo di sistema del Mac (13 pt).
    static func size(_ style: Font.TextStyle) -> CGFloat {
        switch style {
        case .largeTitle: 30
        case .title: 25
        case .title2: 20
        case .title3: 17.5
        case .headline, .body: 15
        case .callout: 14
        case .subheadline: 13.5
        case .footnote: 13
        case .caption: 12.5
        case .caption2: 12
        @unknown default: 15
        }
    }
}

extension EnvironmentValues {
    /// Nella finestra delle Impostazioni i testi hanno la misura del Mac (13 pt):
    /// è piccola, e con i corpi delle pagine sembravano enormi (Thomas, 2026-12-22).
    @Entry var compactText = false
}

extension Font {
    /// SF Pro nello stile di testo indicato (al posto di `.body`, `.caption`…).
    static func df(_ style: Font.TextStyle) -> Font {
        .system(size: DieffeFont.size(style), weight: style == .headline ? .semibold : .regular)
    }

    /// SF Pro a una dimensione fissa (cifre grandi, numeri dei riquadri).
    static func df(size: CGFloat, weight: Font.Weight = .regular, relativeTo style: Font.TextStyle = .body) -> Font {
        .system(size: size, weight: weight)
    }

    /// Dieffe Serif: solo titoli.
    static func dfSerif(size: CGFloat, weight: Font.Weight = .medium, relativeTo style: Font.TextStyle = .largeTitle) -> Font {
        .custom(DieffeFont.serif, size: size, relativeTo: style).weight(weight)
    }
}
