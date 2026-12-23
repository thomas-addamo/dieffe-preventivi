import SwiftUI

/// Il cielo di Dieffe 5 (DF-032): lo stesso dell'annuncio del sito
/// (src/components/shared/launch), usato dall'annuncio e dal conto alla rovescia
/// dell'iPhone e dall'introduzione della nuova app Mac (mac/project.yml lo prende da qui).
///
/// Tutto dipende solo da `t`, i secondi dall'inizio: niente stato da aggiornare.
struct LaunchSky: View {
    enum Style {
        /// Il logo si compone, la polvere si raccoglie ed esplode, poi galleggia.
        case show
        /// Solo stelle che scorrono piano.
        case calm
    }

    let t: Double
    var style: Style = .show

    /// Quando il logo lascia il posto al titolo.
    static let burst = 3.25

    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.init(hex: 0x050914)))
            aurora(context, size)
            if style == .show {
                dust(context, size)
                logo(context, size)
            } else {
                stars(context, size)
            }
        }
        .accessibilityHidden(true)
    }

    // MARK: Fondo

    private func aurora(_ context: GraphicsContext, _ size: CGSize) {
        let big = max(size.width, size.height)
        let sway = sin(t / 14 * .pi) * 0.05
        let lights: [(Double, Double, Double, UInt32, Double)] = [
            (0.16 + sway, 0.2 - sway, 0.62, 0x008CE9, 0.42),
            (0.88 - sway, 0.3 + sway, 0.6, 0x6246EA, 0.4),
            (0.5 + sway, 0.98, 0.6, 0x00B7E9, 0.22),
        ]
        for (x, y, radius, hex, strength) in lights {
            let color = Color(hex: hex)
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .radialGradient(
                Gradient(colors: [color.opacity(strength), color.opacity(strength * 0.35), color.opacity(0)]),
                center: CGPoint(x: x * size.width, y: y * size.height), startRadius: 0, endRadius: radius * big))
        }
    }

    /// Numeri sempre uguali per ogni granello, senza doverli ricordare.
    private static func noise(_ i: Int, _ salt: Double) -> Double {
        let value = sin(Double(i) * 12.9898 + salt * 78.233) * 43758.5453
        return value - value.rounded(.down)
    }

    private static let colors: [Color] = [.init(hex: 0x00B7E9), .init(hex: 0x78AAFF), .white, .init(hex: 0x9678FF)]

    private func stars(_ context: GraphicsContext, _ size: CGSize) {
        for i in 0..<46 {
            let depth = Self.noise(i, 1)
            let x = (Self.noise(i, 2) * size.width - (2 + depth * 6) * t).truncatingRemainder(dividingBy: size.width)
            let y = Self.noise(i, 3) * size.height
            let side = 1 + depth * 1.8
            let alpha = (0.25 + depth * 0.5) * (0.7 + 0.3 * sin(t * 0.9 + Double(i)))
            context.fill(Path(ellipseIn: CGRect(x: x < 0 ? x + size.width : x, y: y, width: side, height: side)),
                         with: .color(Self.colors[i % 4].opacity(alpha)))
        }
    }

    // MARK: Polvere

    /// A spirale verso il logo; con il titolo esplode e resta a galleggiare.
    private func dustPoint(_ i: Int, _ t: Double, _ size: CGSize) -> CGPoint {
        let big = max(size.width, size.height)
        let far = big * (0.35 + Self.noise(i, 4) * 0.45)
        let angle = Self.noise(i, 5) * 2 * .pi
        var radius: Double, turn: Double
        if t < Self.burst {
            let p = max(0, t / Self.burst)
            radius = far * (1 - p * p * p) + 14
            turn = angle + p * p * 2.4
        } else {
            let after = t - Self.burst
            radius = 14 + big * (0.08 + Self.noise(i, 6) * 0.62) * (1 - exp(-after * 2.4)) + after * 3
            turn = angle + 2.4 + (Self.noise(i, 7) - 0.5) * 0.7 + after * 0.012
        }
        return CGPoint(x: size.width / 2 + cos(turn) * radius, y: size.height / 2 + sin(turn) * radius)
    }

    private func dust(_ context: GraphicsContext, _ size: CGSize) {
        for i in 0..<130 {
            let now = dustPoint(i, t, size), before = dustPoint(i, t - 0.035, size)
            let speed = hypot(now.x - before.x, now.y - before.y)
            let side = 1.2 + Self.noise(i, 8) * 2.6
            let alpha = min(1, t * 1.5) * min(1, 0.4 + 0.3 * sin(t * 2 + Double(i)) + min(0.3, speed * 0.03))
            let color = GraphicsContext.Shading.color(Self.colors[i % 4].opacity(max(0, alpha)))
            // Non si traccia una riga tra prima e dopo l'esplosione.
            if speed > 3, !(t > Self.burst && t - 0.035 < Self.burst) {
                var line = Path()
                line.move(to: before)
                line.addLine(to: now)
                context.stroke(line, with: color, style: StrokeStyle(lineWidth: side, lineCap: .round))
            } else {
                context.fill(Path(ellipseIn: CGRect(x: now.x - side / 2, y: now.y - side / 2, width: side, height: side)), with: color)
            }
        }
    }

    // MARK: Logo

    /// Una piastrella alla volta, da fuori schermo; poi i fili scuri che le tengono insieme.
    private func logo(_ context: GraphicsContext, _ size: CGSize) {
        guard t < Self.burst + 1.2 else { return }
        let side = min(min(size.width, size.height) * 0.36, 260)
        let center = CGPoint(x: size.width / 2, y: size.height / 2)

        let leaving = LaunchTime.part(t, from: 3.1, lasting: 0.5)
        if leaving < 1 {
            let breath = 0.94 + 0.06 * LaunchTime.easeOut(LaunchTime.part(t, from: 0, lasting: 3.1))
            let entries: [(Double, Double, Double, Double)] = [(-1.9, -1.1, -40, 0.35), (1.9, 1.1, 40, 0.65), (-1.8, 1.2, 35, 0.95), (1.8, -1.2, -35, 1.25)]
            for (i, piece) in Self.logoPieces.enumerated() {
                var layer = context
                layer.translateBy(x: center.x, y: center.y)
                layer.scaleBy(x: breath * (1 + leaving * leaving * 0.9), y: breath * (1 + leaving * leaving * 0.9))
                layer.opacity = 1 - leaving
                if i < entries.count {
                    let (x, y, degrees, delay) = entries[i]
                    let part = LaunchTime.part(t, from: delay, lasting: 1.15)
                    let left = 1 - LaunchTime.easeOut(part)
                    layer.translateBy(x: x * side * left, y: y * side * left)
                    layer.rotate(by: .degrees(degrees * left))
                    layer.opacity *= min(1, part * 4)
                } else {
                    let grown = LaunchTime.easeOut(LaunchTime.part(t, from: 2.15, lasting: 0.6))
                    guard grown > 0 else { continue }
                    layer.scaleBy(x: grown, y: grown)
                }
                layer.fill(Self.path(piece.points, side: side), with: .color(.init(hex: piece.color)))
            }
        }

        let wave = LaunchTime.part(t, from: 3.2, lasting: 1.1)
        if wave > 0, wave < 1 {
            let radius = side * (0.55 + LaunchTime.easeOut(wave) * 3)
            context.stroke(Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)),
                           with: .color(.init(hex: 0x78D2FF).opacity(0.8 * (1 - wave))), lineWidth: 2)
        }
    }

    private static func path(_ points: [CGPoint], side: Double) -> Path {
        var path = Path()
        path.addLines(points.map { CGPoint(x: ($0.x - 0.5) * side, y: ($0.y - 0.5) * side) })
        path.closeSubpath()
        return path
    }

    /// Il disegno di public/icona_dieffe.svg, in un quadrato da 0 a 1.
    private static let logoPieces: [(points: [CGPoint], color: UInt32)] = [
        ([.init(x: 0.3393, y: 0.1746), .init(x: 0.4956, y: 0.4410), .init(x: 0.3686, y: 0.5164), .init(x: 0.2251, y: 0.6027), .init(x: 0.0676, y: 0.3334)], 0x00B7E9),
        ([.init(x: 0.7759, y: 0.3974), .init(x: 0.9322, y: 0.6639), .init(x: 0.6617, y: 0.8256), .init(x: 0.5042, y: 0.5563)], 0x00B7E9),
        ([.init(x: 0.4422, y: 0.5061), .init(x: 0.5985, y: 0.7726), .init(x: 0.4714, y: 0.8480), .init(x: 0.3280, y: 0.9343), .init(x: 0.1705, y: 0.6650)], 0xB2B4B3),
        ([.init(x: 0.6725, y: 0.0655), .init(x: 0.8300, y: 0.3313), .init(x: 0.5583, y: 0.4937), .init(x: 0.4008, y: 0.2244)], 0xB2B4B3),
        ([.init(x: 0.4039, y: 0.1352), .init(x: 0.4279, y: 0.1760), .init(x: 0.4087, y: 0.1874), .init(x: 0.3871, y: 0.2005), .init(x: 0.3629, y: 0.1591)], 0x274992),
        ([.init(x: 0.5067, y: 0.4648), .init(x: 0.5307, y: 0.5057), .init(x: 0.5115, y: 0.5171), .init(x: 0.4899, y: 0.5301), .init(x: 0.4657, y: 0.4888)], 0x274992),
        ([.init(x: 0.8425, y: 0.3600), .init(x: 0.8665, y: 0.4009), .init(x: 0.8473, y: 0.4123), .init(x: 0.8256, y: 0.4253), .init(x: 0.8015, y: 0.3840)], 0x274992),
        ([.init(x: 0.1752, y: 0.5766), .init(x: 0.1991, y: 0.6175), .init(x: 0.1799, y: 0.6289), .init(x: 0.1583, y: 0.6419), .init(x: 0.1341, y: 0.6006)], 0x274992),
        ([.init(x: 0.6128, y: 0.7996), .init(x: 0.6368, y: 0.8405), .init(x: 0.6176, y: 0.8519), .init(x: 0.5959, y: 0.8649), .init(x: 0.5717, y: 0.8236)], 0x274992),
    ]
}

/// I tempi di una scena: da 0 a 1, e come ci si arriva.
enum LaunchTime {
    static func part(_ t: Double, from start: Double, lasting: Double) -> Double { min(1, max(0, (t - start) / lasting)) }
    static func easeOut(_ p: Double) -> Double { p >= 1 ? 1 : 1 - pow(2, -10 * p) }
}

extension View {
    /// Entra salendo e mettendosi a fuoco, esce dissolvendosi.
    func launchScene(_ t: Double, from start: Double, to end: Double = .infinity) -> some View {
        let entered = LaunchTime.easeOut(LaunchTime.part(t, from: start, lasting: 0.8))
        let gone = end.isFinite ? LaunchTime.part(t, from: end, lasting: 0.4) : 0
        return opacity(entered * (1 - gone))
            .blur(radius: (1 - entered) * 10 + gone * 6)
            .scaleEffect(0.94 + 0.06 * entered + 0.05 * gone * gone)
            .offset(y: (1 - entered) * 24)
    }
}

/// «Dieffe 5», con il 5 colorato.
struct LaunchTitle: View {
    let size: CGFloat

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: size * 0.2) {
            Text("Dieffe").foregroundStyle(.white)
            Text("5").foregroundStyle(LinearGradient(colors: [.init(hex: 0x00B7E9), .init(hex: 0x7DB4FF), .init(hex: 0xA48BFF)],
                                                     startPoint: .topLeading, endPoint: .bottomTrailing))
        }
        .font(.custom(DieffeFont.serif, fixedSize: size).weight(.semibold))
        .lineLimit(1)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}
