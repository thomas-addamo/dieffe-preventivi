import SwiftUI

/// Aspetto dell'app: come il Mac, oppure sempre chiaro o sempre scuro.
/// Stessi nomi e simboli dell'app iPhone.
enum Appearance: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }

    var label: String {
        switch self {
        case .system: "Automatico"
        case .light: "Chiaro"
        case .dark: "Scuro"
        }
    }

    var symbol: String {
        switch self {
        case .system: "circle.lefthalf.filled"
        case .light: "sun.max"
        case .dark: "moon"
        }
    }
}

/// La scelta vale per tutta l'app (finestre, schede, fogli, tendine e avvisi) e
/// resta anche dopo la chiusura. Passa da `NSApp.appearance`: tornando ad
/// «Automatico», `preferredColorScheme(nil)` non ridà subito l'aspetto del Mac.
@MainActor @Observable
final class AppearanceSettings {
    static let shared = AppearanceSettings()
    private static let key = "appearance"

    var choice: Appearance {
        didSet {
            UserDefaults.standard.set(choice.rawValue, forKey: Self.key)
            apply()
        }
    }

    private init() {
        // Per gli screenshot: -DieffeAppearance dark | light (non si salva).
        let forced = UserDefaults.standard.string(forKey: "DieffeAppearance")
        let saved = UserDefaults.standard.string(forKey: Self.key)
        choice = (forced ?? saved).flatMap(Appearance.init) ?? .system
    }

    func apply() {
        NSApp.appearance = switch choice {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
    }
}

/// Le tre voci con la spunta: le stesse accanto alla campanella, nel menu
/// dell'account e in Vista › Aspetto.
struct AppearancePicker: View {
    @Bindable private var settings = AppearanceSettings.shared

    var body: some View {
        Picker("Aspetto", systemImage: settings.choice.symbol, selection: $settings.choice) {
            ForEach(Appearance.allCases) { Label($0.label, systemImage: $0.symbol).tag($0) }
        }
    }
}

/// Il tasto accanto alla campanella: mostra l'aspetto scelto e apre la tendina.
struct AppearanceMenu: View {
    private let settings = AppearanceSettings.shared

    var body: some View {
        Menu {
            AppearancePicker().pickerStyle(.inline)
        } label: {
            Label("Aspetto", systemImage: settings.choice.symbol)
                .contentTransition(.symbolEffect(.replace))
        }
        .menuIndicator(.hidden)
        .help("Aspetto: \(settings.choice.label.lowercased())")
        .accessibilityValue(settings.choice.label)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    /// Prima che compaia la finestra, così non lampeggia nell'altro aspetto.
    func applicationWillFinishLaunching(_ notification: Notification) {
        AppearanceSettings.shared.apply()
        Account.shared.start()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        AppLock.shared.start()
        Updater.shared.start()
        // Bloccata già all'apertura, appena i dati sono pronti.
        Task {
            while Account.shared.state == .loading { try? await Task.sleep(for: .milliseconds(50)) }
            AppLock.shared.lock()
        }
    }

    /// Si torna sull'app: intanto qualcuno può aver cambiato qualcosa dal sito o dall'iPhone.
    func applicationDidBecomeActive(_ notification: Notification) {
        Handoff.signalIfReady()
        if AppLock.shared.isLocked { return AppLock.shared.unlock() }
        guard Account.shared.state == .ready else { return }
        Task { await DataStore.shared.refresh() }
    }

    /// Prima di chiudere si salva quello che manca.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard DataStore.shared.hasWorkToFinish else { return .terminateNow }
        Task {
            await DataStore.shared.finishWriting()
            guard DataStore.shared.hasUnsafeWork else { return sender.reply(toApplicationShouldTerminate: true) }
            let alert = NSAlert()
            alert.messageText = "Ci sono modifiche non salvate"
            alert.informativeText = "Alcune modifiche aspettano la connessione. Se chiudi adesso vanno perse; quelle ai preventivi sono al sicuro su questo Mac."
            alert.addButton(withTitle: "Resta")
            alert.addButton(withTitle: "Chiudi comunque").hasDestructiveAction = true
            let closes = alert.runModal() == .alertSecondButtonReturn
            if !closes { Updater.shared.cancelRestart() }
            sender.reply(toApplicationShouldTerminate: closes)
        }
        return .terminateLater
    }

    func applicationWillTerminate(_ notification: Notification) {
        Updater.shared.installOnQuit()
    }
}
