import SwiftUI
import UIKit

/// Font dell'app (DF-021): Dieffe Sans = Host Grotesk rinominato, Dieffe Serif =
/// Crimson Pro rinominato, SIL OFL 1.1 (licenza in Resources/Fonts/OFL.txt).
/// Dieffe Sans per tutto il testo; Dieffe Serif solo per i titoli grandi delle
/// pagine e per le cifre grandi isolate. Seguono Dynamic Type come i font di sistema.
enum DieffeFont {
    static let sans = "Dieffe Sans"
    static let serif = "Dieffe Serif"

    /// Corpo predefinito di ogni stile di testo (dimensione «Grande» di Dynamic Type).
    static func size(_ style: Font.TextStyle) -> CGFloat {
        switch style {
        case .largeTitle: 34
        case .title: 28
        case .title2: 22
        case .title3: 20
        case .headline, .body: 17
        case .callout: 16
        case .subheadline: 15
        case .footnote: 13
        case .caption: 12
        case .caption2: 11
        @unknown default: 17
        }
    }

    /// Barre di navigazione: titolo grande in Dieffe Serif, titolo piccolo in Dieffe Sans.
    static func applyAppearance() {
        let large = UIFontMetrics(forTextStyle: .largeTitle)
            .scaledFont(for: UIFont(name: "DieffeSerif-Medium", size: 36) ?? .preferredFont(forTextStyle: .largeTitle))
        let inline = UIFontMetrics(forTextStyle: .headline)
            .scaledFont(for: UIFont(name: "DieffeSans-SemiBold", size: 17) ?? .preferredFont(forTextStyle: .headline))
        let bar = UINavigationBar.appearance()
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

    /// Dieffe Serif: solo titoli grandi e cifre grandi isolate.
    static func dfSerif(_ style: Font.TextStyle) -> Font {
        .custom(DieffeFont.serif, size: DieffeFont.size(style), relativeTo: style).weight(.medium)
    }

    /// Dieffe Serif a una dimensione fissa che segue comunque Dynamic Type.
    static func dfSerif(size: CGFloat, relativeTo style: Font.TextStyle = .largeTitle) -> Font {
        .custom(DieffeFont.serif, size: size, relativeTo: style).weight(.medium)
    }
}
