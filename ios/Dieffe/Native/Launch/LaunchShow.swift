import SwiftUI

/// L'annuncio di Dieffe 5 a tutto schermo, come sul sito: 14 secondi, la prima volta
/// senza poterlo chiudere (scelta di Thomas), poi si riduce nel conto alla rovescia.
///   0–3,3 logo · 3,3–6,8 titolo · 6,8–11 la nuova app · 11–14 quanto manca
struct LaunchShow: View {
    let kind: LaunchCountdown.Show
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date.now
    @State private var isLeaving = false
    private let launch = LaunchCountdown.shared

    private static let length = 14.0

    var body: some View {
        GeometryReader { proxy in
            let screen = proxy.frame(in: .global)
            let target = isLeaving ? launch.cardFrame ?? screen : screen
            TimelineView(.animation(paused: reduceMotion)) { context in
                // Con «Riduci movimento» si vede solo la data.
                let t = reduceMotion ? 100 : context.date.timeIntervalSince(start)
                ZStack {
                    LaunchSky(t: t)
                    scenes(t, screen.size).opacity(isLeaving ? 0 : 1)
                }
            }
            .mask {
                RoundedRectangle(cornerRadius: isLeaving ? LaunchCard.corner : 0, style: .continuous)
                    .frame(width: target.width, height: target.height)
                    .position(x: target.midX - screen.minX, y: target.midY - screen.minY)
            }
            .opacity(isLeaving && launch.cardFrame == nil ? 0 : 1)
        }
        .ignoresSafeArea()
        .overlay(alignment: .topTrailing) {
            if kind == .replay, !isLeaving {
                Button("Chiudi", systemImage: "xmark") { leave() }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
                    .controlSize(.large)
                    .tint(.white)
                    .environment(\.colorScheme, .dark)
                    .padding(16)
            }
        }
        .contentShape(.rect)
        .statusBarHidden(!isLeaving)
        .persistentSystemOverlays(.hidden)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .task {
            #if DEBUG
            // -DieffeLaunchFrom 7: parte da quel secondo (solo per le prove).
            start = .now.addingTimeInterval(-UserDefaults.standard.double(forKey: "DieffeLaunchFrom"))
            #endif
            try? await Task.sleep(for: .seconds(Self.length - Date.now.timeIntervalSince(start)))
            if !Task.isCancelled { leave() }
        }
    }

    private func leave() {
        guard !isLeaving else { return }
        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .smooth(duration: 0.75)) { isLeaving = true } completion: {
            launch.finish()
        }
    }

    private func scenes(_ t: Double, _ size: CGSize) -> some View {
        ZStack {
            VStack(spacing: 14) {
                Text("Sta per arrivare").font(.system(size: 19, weight: .medium)).foregroundStyle(.white.opacity(0.75))
                LaunchTitle(size: min(size.width * 0.21, 150))
                Text("Riscritta da zero.\nFatta per il Mac.").font(.system(size: 21)).foregroundStyle(.white.opacity(0.85))
            }
            .launchScene(t, from: LaunchSky.burst, to: 6.5)

            VStack(spacing: 34) {
                LaunchMiniApp(t: t)
                    .frame(maxWidth: 420)
                    .rotation3DEffect(.degrees(26 * (1 - LaunchTime.easeOut(LaunchTime.part(t, from: 6.8, lasting: 2.4)))), axis: (1, 0, 0), perspective: 0.5)
                ZStack {
                    caption("Un'app vera per il Mac").launchScene(t, from: 6.95, to: 7.95)
                    caption("Veloce anche nei preventivi più lunghi").launchScene(t, from: 8.3, to: 9.3)
                    caption("Lavora anche senza connessione").launchScene(t, from: 9.65)
                }
                .frame(height: 76)
            }
            .launchScene(t, from: 6.8, to: 10.7)

            VStack(spacing: 20) {
                Text("24 dicembre, ore 12:00").font(.system(size: 25, weight: .semibold))
                LaunchDigits(date: launch.date, size: min(size.width * 0.135, 110))
                Text("Dieffe 5 su Mac e iPhone").font(.system(size: 19)).foregroundStyle(.white.opacity(0.85))
            }
            .launchScene(t, from: 11.1)
        }
        .multilineTextAlignment(.center)
        .foregroundStyle(.white)
        .padding(.horizontal, 22)
        .frame(width: size.width, height: size.height)
    }

    private func caption(_ text: String) -> some View {
        Text(text).font(.system(size: 26, weight: .semibold))
    }
}

/// Una finestra della nuova app per Mac, con dati inventati.
private struct LaunchMiniApp: View {
    let t: Double

    private static let rows: [(String, String, Color)] = [
        ("Ristrutturazione bagno", "8.450 €", .green),
        ("Rifacimento tetto", "27.900 €", .blue),
        ("Cappotto termico", "41.200 €", .green),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                ForEach([0xFF5F57, 0xFEBC2E, 0x28C840] as [UInt32], id: \.self) { Circle().fill(Color(hex: $0)).frame(width: 10, height: 10) }
            }
            Text("Buongiorno").font(.custom(DieffeFont.serif, fixedSize: 25).weight(.semibold))
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Accettati a dicembre").font(.system(size: 13)).opacity(0.86)
                    Text("52.400 €").font(.system(size: 27, weight: .bold))
                }
                Spacer()
                HStack(alignment: .bottom, spacing: 6) {
                    ForEach(Array([20, 31, 24, 40, 35, 56].enumerated()), id: \.offset) { i, height in
                        Capsule().fill(.white.opacity(i == 5 ? 1 : 0.5))
                            .frame(width: 9, height: Double(height) * LaunchTime.easeOut(LaunchTime.part(t, from: 7.3 + Double(i) * 0.07, lasting: 0.9)))
                    }
                }
                .frame(height: 56, alignment: .bottom)
            }
            .padding(14)
            .background(LinearGradient(colors: [.init(hex: 0x1F4FD8), .init(hex: 0x6D3FE0)], startPoint: .leading, endPoint: .trailing), in: .rect(cornerRadius: 16))
            ForEach(Self.rows, id: \.0) { name, total, color in
                HStack(spacing: 9) {
                    Circle().fill(color).frame(width: 8, height: 8)
                    Text(name)
                    Spacer()
                    Text(total).fontWeight(.semibold)
                }
                .font(.system(size: 14))
            }
        }
        .padding(18)
        .background(Color(hex: 0x171B28).opacity(0.94), in: .rect(cornerRadius: 22))
        .overlay { RoundedRectangle(cornerRadius: 22).strokeBorder(.white.opacity(0.15)) }
        .shadow(color: .init(hex: 0x0078FF).opacity(0.45), radius: 40, y: 20)
        .accessibilityHidden(true)
    }
}
