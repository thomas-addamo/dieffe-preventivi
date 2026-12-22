import SwiftUI

/// Pulsanti sempre a capsula (richiesta di Thomas). Da solo il Mac fa tondi solo
/// quelli grandi e squadra quelli di misura normale: la forma si imposta sulla
/// finestra (`MainWindow`) e di nuovo qui, perché le tendine non la ereditano.
extension View {
    func roundPopover(isPresented: Binding<Bool>, @ViewBuilder content: @escaping () -> some View) -> some View {
        popover(isPresented: isPresented, arrowEdge: .bottom) {
            content().buttonBorderShape(.capsule)
        }
    }

    /// Tendine e pulsanti accanto alle capsule dei filtri: stesso carattere e stessa altezza.
    func barControls() -> some View {
        font(.df(.callout).weight(.medium)).controlSize(.large)
    }
}
