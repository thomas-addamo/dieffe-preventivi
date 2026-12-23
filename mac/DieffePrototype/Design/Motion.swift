import SwiftUI

/// Le molle dell'app, una volta per tutte (PROGETTO.md §6.1).
/// Con «Riduci movimento» ogni movimento diventa una dissolvenza breve: usa
/// `Motion.resolve(_:reduceMotion:)` o il modificatore `.dieffeAnimation`.
enum Motion {
    /// Selezione, hover, pulsanti, filtri.
    static let snappy: Animation = .snappy(duration: 0.25)
    /// Pannelli che si aprono, ispettore, righe che entrano ed escono.
    static let smooth: Animation = .smooth(duration: 0.35)
    /// Vetro che si fonde e si divide, barra d'azione che compare.
    static let glass: Animation = .bouncy(duration: 0.4, extraBounce: 0.05)
    /// Totali, KPI e contatori (con `.contentTransition(.numericText(value:))`).
    static let number: Animation = .smooth(duration: 0.5)
    /// Cambio di sezione.
    static let page: Animation = .smooth(duration: 0.3)
    /// Al posto di tutto il resto con «Riduci movimento».
    static let reduced: Animation = .easeInOut(duration: 0.15)

    static func resolve(_ animation: Animation, reduceMotion: Bool) -> Animation {
        reduceMotion ? reduced : animation
    }
}

/// Entrata di una pagina: dissolvenza e 8 pt di salita (solo dissolvenza con «Riduci movimento»).
/// Va messa sul contenuto **dentro** lo scorrimento: se muove anche lo sfondo e lo
/// scorrimento, la barra in alto cambia colore e si stacca finché l'entrata non finisce.
struct PageEntrance: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var visible = false

    func body(content: Content) -> some View {
        content
            .opacity(visible ? 1 : 0)
            .offset(y: visible || reduceMotion ? 0 : 8)
            .onAppear {
                withAnimation(Motion.resolve(Motion.page, reduceMotion: reduceMotion)) { visible = true }
            }
    }
}

extension View {
    func pageEntrance() -> some View { modifier(PageEntrance()) }
}
