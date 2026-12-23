import SwiftUI

// MARK: - Comportamento comune delle schede

/// Scheda cliccabile: al passaggio del puntatore si solleva di 1 pt e il bordo
/// si fa più scuro; alla pressione si stringe appena. Molla `snappy`.
/// Con «Riduci movimento» resta ferma e cambia solo il bordo.
struct CardButtonStyle: ButtonStyle {
    var radius: CGFloat = Theme.cardRadius

    func makeBody(configuration: Configuration) -> some View {
        CardButtonBody(configuration: configuration, radius: radius)
    }
}

private struct CardButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let radius: CGFloat
    @State private var hovering = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let lift = hovering && !reduceMotion
        configuration.label
            .overlay {
                RoundedRectangle(cornerRadius: radius)
                    .strokeBorder(.primary.opacity(hovering ? 0.14 : 0), lineWidth: 0.5)
            }
            .shadow(color: .black.opacity(lift ? 0.08 : 0), radius: 10, y: 4)
            .offset(y: lift ? -1 : 0)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.985 : 1)
            .onHover { hovering = $0 }
            .animation(Motion.resolve(Motion.snappy, reduceMotion: reduceMotion), value: hovering)
            .animation(Motion.resolve(Motion.snappy, reduceMotion: reduceMotion), value: configuration.isPressed)
    }
}

/// Una cifra che all'apertura della Home «rotola» da zero al suo valore
/// (`numericText`, come nell'app Borsa) e poi segue ogni cambiamento.
/// Il «via» lo dà la Home una volta sola (`homeNumbersRevealed`): se la
/// scheda viene ricreata, per esempio stringendo la finestra, non riparte da zero.
struct RollingNumber: View {
    let value: Double
    let format: (Double) -> String
    @Environment(\.homeNumbersRevealed) private var revealed
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let current = revealed ? value : 0
        Text(format(current))
            .monospacedDigit()
            .contentTransition(.numericText(value: current))
            .animation(Motion.resolve(Motion.number, reduceMotion: reduceMotion), value: current)
            .accessibilityLabel(format(value))
    }
}

extension EnvironmentValues {
    /// Falso per un attimo all'apertura della Home, poi vero: le cifre rotolano.
    @Entry var homeNumbersRevealed = true
}
