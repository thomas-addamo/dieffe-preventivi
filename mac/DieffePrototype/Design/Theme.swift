import SwiftUI

/// Misure, raggi e colori dell'app (PROGETTO.md §3 e §4).
enum Theme {
    // MARK: Finestra (PROGETTO.md §3)
    static let windowDefault = CGSize(width: 1440, height: 900)
    static let windowMin = CGSize(width: 1080, height: 700)
    static let sidebarWidth: (min: CGFloat, ideal: CGFloat, max: CGFloat) = (210, 236, 300)
    static let inspectorWidth: (min: CGFloat, ideal: CGFloat, max: CGFloat) = (280, 320, 420)

    // MARK: Spazi (griglia da 4 pt)
    static let pageMargin: CGFloat = 24
    static let cardSpacing: CGFloat = 12
    static let cardPadding: CGFloat = 14

    // MARK: Raggi (gli elementi interni sono concentrici: ConcentricRectangle)
    static let cardRadius: CGFloat = 14
    static let photoRadius: CGFloat = 10

    // MARK: Colori
    /// Fondo delle schede: bianco nel chiaro, grigio scuro nello scuro.
    static let cardFill = Color(nsColor: .init(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(white: 0.155, alpha: 1)
            : NSColor.white
    })
    /// Fondo delle pagine, sotto le schede.
    static let pageFill = Color(nsColor: .init(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(white: 0.105, alpha: 1)
            : NSColor(calibratedRed: 0.962, green: 0.965, blue: 0.972, alpha: 1)
    })
    /// Scritte dei lavori extra: l'arancio di sistema, su fondo chiaro, si legge poco.
    static let extraInk = Color(nsColor: .init(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(calibratedRed: 0.98, green: 0.72, blue: 0.30, alpha: 1)
            : NSColor(calibratedRed: 0.69, green: 0.33, blue: 0.03, alpha: 1)
    })
    /// Il blu dell'app per le scritte: nello scuro uno più chiaro, sennò si legge poco.
    static let accentInk = Color.adaptive(light: 0x1E40AF, dark: 0x9DB8FF)
    static let hairline = Color(nsColor: .separatorColor)
}

/// Scheda di contenuto: fondo pieno, bordo 0,5 pt, nessuna ombra (PROGETTO.md §4.3).
/// Gli elementi interni prendono il raggio concentrico da `containerShape`.
struct CardBackground: ViewModifier {
    var radius: CGFloat = Theme.cardRadius
    var padding: CGFloat = Theme.cardPadding

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(Theme.cardFill, in: .rect(cornerRadius: radius))
            .overlay(RoundedRectangle(cornerRadius: radius).strokeBorder(Theme.hairline, lineWidth: 0.5))
            .containerShape(.rect(cornerRadius: radius))
    }
}

extension View {
    func card(radius: CGFloat = Theme.cardRadius, padding: CGFloat = Theme.cardPadding) -> some View {
        modifier(CardBackground(radius: radius, padding: padding))
    }
}

extension Color {
    /// Colore da esadecimale, come nell'app iPhone (`HomeDashboard.swift`).
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }

    /// Un colore per il chiaro e uno per lo scuro.
    static func adaptive(light: UInt32, dark: UInt32) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            NSColor(Color(hex: appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light))
        })
    }
}
