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
