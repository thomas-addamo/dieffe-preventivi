import Observation
import SwiftUI

/// Uscita di Dieffe 5 (DF-032): la data la decide il sito (src/lib/launch.ts,
/// GET /api/public/launch); qui c'è solo quella di partenza, per quando manca la rete.
@MainActor
@Observable
final class LaunchCountdown {
    static let shared = LaunchCountdown()

    enum Show { case first, replay }

    private(set) var date: Date
    /// L'annuncio a tutto schermo: la prima volta da solo, poi toccando il conto alla rovescia.
    var show: Show?
    /// Dove sta il conto alla rovescia nella Home: l'annuncio si riduce lì.
    @ObservationIgnored var cardFrame: CGRect?

    private static let dateKey = "launchAt"
    private static let seenKey = "launchShowSeen"

    private init() {
        let saved = UserDefaults.standard.double(forKey: Self.dateKey)
        date = saved > 0 ? Date(timeIntervalSince1970: saved) : Date(timeIntervalSince1970: 1_798_110_000) // 24/12/2026, 12:00
        checkEnd()
    }

    var isBefore: Bool { Date.now < date }
    /// Dopo l'uscita la scheda dice per un giorno che è arrivata, poi sparisce da sola
    /// (scelta di Thomas).
    private(set) var isVisible = true
    private var end: Date { date.addingTimeInterval(86400) }

    /// Ad app aperta: aspetta l'uscita (`onLaunch`), poi la fine.
    func follow(onLaunch: () -> Void) async {
        for moment in [date, end] where moment > .now {
            try? await Task.sleep(for: .seconds(moment.timeIntervalSinceNow + 0.05))
            guard !Task.isCancelled else { return }
            if moment == date { onLaunch() }
        }
        checkEnd()
    }

    private func checkEnd() { isVisible = .now < end }

    func showFirstTime() {
        guard isBefore, show == nil, !UserDefaults.standard.bool(forKey: Self.seenKey) else { return }
        show = .first
    }

    /// Si segna alla fine: chiudendo l'app a metà, la volta dopo si rivede.
    func finish() {
        UserDefaults.standard.set(true, forKey: Self.seenKey)
        show = nil
    }

    func refresh() async {
        struct Launch: Decodable { let at: String }
        guard let launch: Launch = try? await APIClient.shared.get("/api/public/launch"),
              let new = try? Date(launch.at, strategy: .iso8601.year().month().day().time(includingFractionalSeconds: true)) else { return }
        UserDefaults.standard.set(new.timeIntervalSince1970, forKey: Self.dateKey)
        if new != date { date = new }
        checkEnd()
    }
}

/// Le cifre grandi al centro; i giorni solo se ce ne sono.
struct LaunchDigits: View {
    let date: Date
    var size: CGFloat = 44

    var body: some View {
        // Dal secondo intero dell'uscita: le cifre cambiano al momento giusto.
        TimelineView(.periodic(from: date.addingTimeInterval(-(date.timeIntervalSinceNow.rounded(.up))), by: 1)) { context in
            let left = max(0, Int(date.timeIntervalSince(context.date).rounded()))
            let (days, hours, minutes) = (left / 86400, left % 86400 / 3600, left % 3600 / 60)
            HStack(alignment: .top, spacing: size * 0.36) {
                if days > 0 { unit(days, days == 1 ? "giorno" : "giorni") }
                unit(hours, hours == 1 ? "ora" : "ore")
                unit(minutes, minutes == 1 ? "minuto" : "minuti")
                unit(left % 60, left % 60 == 1 ? "secondo" : "secondi")
            }
            .animation(.snappy(duration: 0.3), value: left)
            .accessibilityElement()
            .accessibilityLabel("Mancano \(days) giorni, \(hours) ore e \(minutes) minuti")
        }
    }

    private func unit(_ value: Int, _ label: String) -> some View {
        VStack(spacing: 0) {
            Text(value, format: .number.precision(.integerLength(2...)))
                .font(.system(size: size, weight: .bold))
                .monospacedDigit()
                .contentTransition(.numericText(countsDown: true))
            Text(label)
                .font(.system(size: max(12, size * 0.25)))
                .foregroundStyle(.white.opacity(0.75))
        }
        .lineLimit(1)
        .fixedSize()
    }
}

/// Il conto alla rovescia in cima alla Home, al centro. Toccandolo si rivede l'annuncio.
struct LaunchCard: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let launch = LaunchCountdown.shared
    @State private var isBefore = LaunchCountdown.shared.isBefore

    var body: some View {
        Button { if isBefore { launch.show = .replay } } label: { content }
            .buttonStyle(.plain)
            .accessibilityHint(isBefore ? "Rivedi l'annuncio" : "")
            // Allo scoccare dell'ora la scheda cambia da sola.
            .task(id: launch.date) {
                isBefore = launch.isBefore
                await launch.follow { withAnimation(.smooth) { isBefore = false } }
            }
    }

    private var content: some View {
        VStack(spacing: 12) {
            LaunchTitle(size: 40)
            if isBefore {
                LaunchDigits(date: launch.date)
                Text(launch.date.formatted(Self.day))
                    .font(.df(.subheadline))
                    .foregroundStyle(.white.opacity(0.8))
            } else {
                Text("È arrivata. La nuova app per Mac è pronta.")
                    .font(.df(.body))
                    .multilineTextAlignment(.center)
            }
        }
        .foregroundStyle(.white)
        .padding(.vertical, 22)
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity)
        .background {
            TimelineView(.animation(minimumInterval: 1 / 20, paused: reduceMotion)) { context in
                LaunchSky(t: context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 100_000), style: .calm)
            }
        }
        .clipShape(.rect(cornerRadius: Self.corner, style: .continuous))
        .contentShape(.rect(cornerRadius: Self.corner))
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { launch.cardFrame = $0 }
        .onDisappear { launch.cardFrame = nil }
    }

    static let corner: CGFloat = 28
    private static let day = Date.VerbatimFormatStyle(
        format: "\(day: .defaultDigits) \(month: .wide), ore \(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased)):\(minute: .twoDigits)",
        locale: Locale(identifier: "it_IT"), timeZone: .current, calendar: .current)
}
