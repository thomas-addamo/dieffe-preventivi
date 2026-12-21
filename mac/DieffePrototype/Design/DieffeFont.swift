import SwiftUI

/// Font dell'app (DF-021): Dieffe Sans = Host Grotesk rinominato, Dieffe Serif =
/// Crimson Pro rinominato, SIL OFL 1.1. Dieffe Sans per tutto il testo, cifre
/// comprese; Dieffe Serif solo per i titoli (decisione del 2026-12-12).
///
/// Versione Mac di `ios/Dieffe/Native/DieffeFont.swift`: stessi nomi (`.df`,
/// `.dfSerif`) ma corpi da Mac (il testo di sistema del Mac è 13 pt, non 17).
/// Come sull'iPhone i corpi sono 1 punto sopra quelli di sistema: Dieffe Sans
/// ha la x più bassa di SF.
enum DieffeFont {
    static let sans = "Dieffe Sans"
    static let serif = "Dieffe Serif"

    static func size(_ style: Font.TextStyle) -> CGFloat {
        switch style {
        case .largeTitle: 28
        case .title: 23
        case .title2: 18
        case .title3: 16
        case .headline, .body: 14
        case .callout: 13
        case .subheadline: 12.5
        case .footnote: 12
        case .caption: 11.5
        case .caption2: 11
        @unknown default: 14
        }
    }
}

extension Font {
    /// Dieffe Sans nello stile di testo indicato (al posto di `.body`, `.caption`…).
    static func df(_ style: Font.TextStyle) -> Font {
        let font = Font.custom(DieffeFont.sans, size: DieffeFont.size(style), relativeTo: style)
        return style == .headline ? font.weight(.semibold) : font
    }

    /// Dieffe Sans a una dimensione fissa che segue comunque la dimensione del testo di sistema.
    static func df(size: CGFloat, weight: Font.Weight = .regular, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom(DieffeFont.sans, size: size, relativeTo: style).weight(weight)
    }

    /// Dieffe Serif: solo titoli.
    static func dfSerif(size: CGFloat, weight: Font.Weight = .medium, relativeTo style: Font.TextStyle = .largeTitle) -> Font {
        .custom(DieffeFont.serif, size: size, relativeTo: style).weight(weight)
    }
}
