import Network
import SwiftUI

/// C'è la connessione? Quando manca, chi scrive nella coda aspetta qui e l'app
/// continua con la copia che ha sul Mac (`Shelf`).
@Observable
@MainActor
final class Connection {
    static let shared = Connection()

    /// Nella coda delle modifiche non ci si arrende: si aspetta che torni.
    @TaskLocal static var waits = false

    private(set) var isOffline = false
    /// Appena tornata: lo si dice per qualche secondo.
    private(set) var isBack = false
    /// Le modifiche in coda (non i preventivi, che si salvano sul Mac).
    var queued = 0

    @ObservationIgnored private let monitor = NWPathMonitor()
    @ObservationIgnored private var retry: Task<Void, Never>?
    @ObservationIgnored private var checking = false

    private init() {}

    func start() {
        monitor.pathUpdateHandler = { path in
            let hasNetwork = path.status == .satisfied
            Task { @MainActor in
                // La copia di prova sta su questo Mac: la rete non c'entra.
                guard Server.shared.source == .real else { return }
                if !hasNetwork { self.lost() } else if self.isOffline { await self.check() }
            }
        }
        monitor.start(queue: .main)
    }

    func lost() {
        guard !isOffline, Server.shared.source.isLive else { return }
        isOffline = true
        isBack = false
        retry = Task {
            // Un singhiozzo non merita un avviso.
            try? await Task.sleep(for: .seconds(3))
            if isOffline, Account.shared.state == .ready {
                Account.shared.notice = "Sei senza connessione. Continua pure: quello che scrivi nei preventivi resta su questo Mac e si salva da solo quando torna."
            }
            while isOffline, !Task.isCancelled {
                await check()
                if isOffline { try? await Task.sleep(for: .seconds(8)) }
            }
        }
    }

    func check() async {
        guard !checking else { return }
        checking = true
        let answers = await Server.shared.answers()
        checking = false
        if answers { restored() } else { lost() }
    }

    private func restored() {
        guard isOffline else { return }
        isOffline = false
        retry?.cancel()
        withAnimation(Motion.smooth) { isBack = true }
        Task {
            await DataStore.shared.backOnline()
            try? await Task.sleep(for: .seconds(4))
            withAnimation(Motion.smooth) { isBack = false }
        }
    }

    /// Cambiando dati o utente si riparte da capo.
    func reset() {
        retry?.cancel()
        isOffline = false
        isBack = false
        queued = 0
    }

    /// Torna quando c'è di nuovo la connessione; se intanto si è usciti, si lascia perdere.
    func wait() async throws {
        let visit = DataStore.shared.visit
        while isOffline, visit == DataStore.shared.visit { try await Task.sleep(for: .milliseconds(300)) }
        if visit != DataStore.shared.visit { throw CancellationError() }
    }
}

/// In fondo alla barra laterale, sopra il proprio nome: compare solo quando serve.
struct ConnectionRow: View {
    private let connection = Connection.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            if connection.isOffline || connection.isBack {
                HStack(spacing: SidebarMetrics.iconTextSpacing) {
                    Image(systemName: connection.isOffline ? "wifi.slash" : "wifi")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(connection.isOffline ? AnyShapeStyle(Theme.extraInk) : AnyShapeStyle(.green))
                        .contentTransition(.symbolEffect(.replace))
                        .frame(width: SidebarMetrics.iconColumn)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(connection.isOffline ? "Senza connessione" : "Di nuovo in linea").font(.df(.callout).weight(.medium))
                        Text(detail).font(.df(size: 12, relativeTo: .caption)).foregroundStyle(.secondary)
                    }
                    .lineLimit(1)
                    Spacer(minLength: 0)
                }
                .padding(.leading, SidebarMetrics.iconLeading)
                .padding(.trailing, SidebarMetrics.trailing)
                .frame(height: 44)
                .help(connection.isOffline ? "I preventivi si salvano su questo Mac e partono da soli quando torna la connessione" : "")
                .accessibilityElement(children: .combine)
                .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .bottom)))
            }
        }
        .animation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion), value: connection.isOffline)
    }

    private var detail: String {
        guard connection.isOffline else { return "Tutto aggiornato" }
        if connection.queued > 0 { return Format.count(connection.queued, "modifica in attesa", "modifiche in attesa") }
        guard let date = DataStore.shared.dataDate else { return "Riprovo da solo" }
        let time = date.formatted(.dateTime.hour().minute().locale(Locale(identifier: "it_IT")))
        return Calendar.current.isDateInToday(date) ? "Dati delle \(time)" : "Dati del \(Format.date(date)), \(time)"
    }
}
