import SwiftUI

/// L'introduzione di Dieffe 5: solo la prima volta che si apre l'app, poi mai più (DF-032).
/// Il cielo e il logo sono gli stessi dell'annuncio (ios/Dieffe/Native/Launch/LaunchSky.swift).
@MainActor
@Observable
final class Intro {
    static let shared = Intro()
    private static let key = "introSeen"

    private(set) var isPlaying = !UserDefaults.standard.bool(forKey: key)

    /// Si segna alla fine: chiudendo l'app a metà, la volta dopo si rivede.
    func finish() {
        UserDefaults.standard.set(true, forKey: Self.key)
        isPlaying = false
    }
}

/// 0–3,3 logo · 3,3–6,8 titolo · 6,8–11 cosa c'è di nuovo · 11–13,5 si comincia.
struct IntroScreen: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date.now

    var body: some View {
        GeometryReader { proxy in
            TimelineView(.animation(paused: reduceMotion)) { context in
                // Con «Riduci movimento»: solo il titolo, fermo.
                let t = reduceMotion ? 6 : context.date.timeIntervalSince(start)
                ZStack {
                    LaunchSky(t: t)
                    scenes(t, proxy.size)
                }
            }
        }
        .ignoresSafeArea()
        .navigationTitle("Dieffe")
        .toolbar(removing: .title)
        .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
        .task {
            start = .now
            try? await Task.sleep(for: .seconds(reduceMotion ? 4 : 13.5))
            guard !Task.isCancelled else { return }
            withAnimation(.easeInOut(duration: reduceMotion ? 0.2 : 0.9)) { Intro.shared.finish() }
        }
    }

    private func scenes(_ t: Double, _ size: CGSize) -> some View {
        ZStack {
            VStack(spacing: 10) {
                Text("Ecco").font(.system(size: 22, weight: .medium)).foregroundStyle(.white.opacity(0.75))
                LaunchTitle(size: min(size.width * 0.16, 210))
                Text("Riscritta da zero. Fatta per il Mac.").font(.system(size: 24)).foregroundStyle(.white.opacity(0.85))
            }
            .launchScene(t, from: LaunchSky.burst, to: 6.4)

            VStack(alignment: .leading, spacing: 30) {
                line("bolt.fill", "Veloce anche nei preventivi più lunghi").launchScene(t, from: 6.9)
                line("wifi.slash", "Lavora anche senza connessione").launchScene(t, from: 7.8)
                line("tray.full.fill", "Preventivi, clienti e cantieri sono già qui").launchScene(t, from: 8.7)
            }
            .launchScene(t, from: 6.8, to: 10.8)

            Text("Iniziamo.")
                .font(.custom(DieffeFont.serif, fixedSize: min(size.width * 0.09, 110)).weight(.semibold))
                .launchScene(t, from: 11.2)
        }
        .foregroundStyle(.white)
        .padding(40)
        .frame(width: size.width, height: size.height)
    }

    private func line(_ symbol: String, _ text: String) -> some View {
        HStack(spacing: 20) {
            Image(systemName: symbol)
                .foregroundStyle(LinearGradient(colors: [.init(hex: 0x00B7E9), .init(hex: 0xA48BFF)], startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: 44)
                .accessibilityHidden(true)
            Text(text)
        }
        .font(.system(size: 31, weight: .semibold))
    }
}
