import SwiftUI

/// L'app Mac nativa (DF-023, DF-024): parla con lo stesso server del sito e dell'iPhone.
@main
struct PrototypeApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate

    var body: some Scene {
        // Una finestra per scheda del Mac (decisione di Thomas, PROGETTO §7.4):
        // senza valore è la finestra normale, con l'id di un preventivo o di un
        // cantiere si apre lì, in una scheda accanto.
        WindowGroup("Dieffe", id: "main", for: String.self) { $id in
            MainWindow(open: id)
                .frame(minWidth: Theme.windowMin.width, minHeight: Theme.windowMin.height)
        }
        .defaultSize(Theme.windowDefault)
        .windowResizability(.contentMinSize)
        .windowToolbarStyle(.unified)
        .commands { AppCommands() }

        // Una finestra vera, non `Settings`: si ridimensiona e ha l'elenco a lato.
        Window("Impostazioni", id: SettingsState.windowID) { SettingsWindow() }
            .defaultSize(width: 820, height: 600)
            .windowResizability(.contentMinSize)
            .restorationBehavior(.disabled)
            .commandsRemoved()
    }
}

/// L'introduzione (solo la prima volta), l'accesso, e poi l'app: a ogni entrata le
/// finestre ripartono da capo. Sotto l'introduzione i dati si caricano lo stesso.
struct MainWindow: View {
    let open: String?
    private let account = Account.shared
    private let intro = Intro.shared

    var body: some View {
        ZStack {
            if intro.isPlaying {
                IntroScreen().transition(.opacity)
            } else if account.state == .ready {
                ReadyWindow(open: open).transition(.opacity)
            } else {
                LoginScreen().transition(.opacity)
            }
        }
        .appNotice()
    }
}

/// Una finestra: il suo stato (selezione) e i dati condivisi.
private struct ReadyWindow: View {
    @State private var model: AppModel
    private let open: String?
    private let account = Account.shared

    init(open id: String?) {
        open = id
        _model = State(initialValue: AppModel(open: id))
    }

    var body: some View {
        RootView()
            .environment(model)
            .focusedSceneValue(\.appModel, model)
            // Pulsanti a capsula ovunque; per le tendine vedi `roundPopover`.
            .buttonBorderShape(.capsule)
            .background(WindowTabbing { model.tabExits += 1 })
            .disabled(account.isSwitching)
            .overlay { if account.isSwitching { SwitchingVeil().transition(.opacity) } }
            // Un altro utente: stessa finestra, stato e dati da capo.
            .onChange(of: account.isSwitching) { _, isSwitching in if isSwitching { model = AppModel(open: nil) } }
            .onChange(of: account.visit) { model = AppModel(open: open) }
    }
}

private struct SwitchingVeil: View {
    var body: some View {
        ProgressView("Apro l'app…")
            .font(.df(.callout))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.pageFill)
            .ignoresSafeArea()
    }
}

/// Le finestre dell'app si uniscono in schede, come Safari e il Finder.
private struct WindowTabbing: NSViewRepresentable {
    /// Si è passati a un'altra scheda della stessa finestra (non a un'altra app).
    let onTabHidden: () -> Void

    func makeNSView(context: Context) -> NSView { Probe(onTabHidden: onTabHidden) }
    func updateNSView(_ nsView: NSView, context: Context) {}

    private final class Probe: NSView {
        private let onTabHidden: () -> Void

        init(onTabHidden: @escaping () -> Void) {
            self.onTabHidden = onTabHidden
            super.init(frame: .zero)
        }

        @available(*, unavailable) required init?(coder: NSCoder) { nil }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            NotificationCenter.default.removeObserver(self)
            guard let window else { return }
            window.tabbingIdentifier = "dieffe"
            window.tabbingMode = .preferred
            NotificationCenter.default.addObserver(self, selector: #selector(visibilityChanged),
                                                   name: NSWindow.didChangeOcclusionStateNotification, object: window)
        }

        @objc private func visibilityChanged() {
            guard let window, !window.occlusionState.contains(.visible),
                  let selected = window.tabGroup?.selectedWindow, selected !== window else { return }
            onTabHidden()
        }
    }
}

extension FocusedValues {
    @Entry var appModel: AppModel?
}

/// Barra dei menu: le stesse voci e scorciatoie dell'app di oggi (electron/menu.ts).
struct AppCommands: Commands {
    @FocusedValue(\.appModel) private var model
    @Environment(\.openWindow) private var openWindow

    var body: some Commands {
        CommandGroup(replacing: .appInfo) {
            Button("Informazioni su Dieffe") { openSettings(.about) }
            Button("Novità di questa versione") { openSettings(.news) }
            Button("Controlla aggiornamenti…") {
                openSettings(.about)
                Task { await Updater.shared.check() }
            }
        }
        CommandGroup(replacing: .appSettings) {
            Button("Impostazioni…") { openWindow(id: SettingsState.windowID) }
                .keyboardShortcut(",")
            Button("Profilo") { openSettings(.account) }
        }
        CommandGroup(replacing: .newItem) {
            Button("Nuovo preventivo…") { model?.quoteSheet = .new() }
                .keyboardShortcut("n")
            Button("Nuovo lavoro extra…") { model?.startNewExtra() }
                .keyboardShortcut("n", modifiers: [.command, .shift])
            Button("Nuovo cliente…") { model?.startNewClient() }
            Button("Nuova comunicazione") { model?.startNewLetter() }
                .keyboardShortcut("n", modifiers: [.command, .option])
            Button("Nuovo utente…") { model?.startNewUser() }.disabled(model?.isAdmin != true)
            Button("Duplica preventivo…") {
                if case .quote(let id) = model?.selection { model?.quoteSheet = .duplicate(id) }
            }
            .keyboardShortcut("d", modifiers: [.command, .shift])
            .disabled(!isOnMainQuote)
            Divider()
            Button("Importa preventivo da file…") { model?.quoteSheet = .importFile }
                .keyboardShortcut("o")
            Divider()
            Button("Nuova scheda") { openWindow(id: "main") }
                .keyboardShortcut("t")
        }
        CommandGroup(replacing: .help) {
            Button("Chiedi all'assistente…") { openHelp(.assistant) }
                .keyboardShortcut("/", modifiers: [.command, .shift])
            Button("Scrivi all'amministratore…") { openHelp(.admin) }
        }
        SidebarCommands()
        CommandGroup(before: .sidebar) {
            Button("Aggiorna i dati") { Task { await DataStore.shared.refresh(force: true) } }
                .keyboardShortcut("r")
                .disabled(model == nil || !Account.shared.isLive)
            AppearancePicker()
            Divider()
        }
        InspectorCommands()
        ToolbarCommands()
        EditorMenu()
        CommandMenu("Vai") {
            ForEach(AppSection.allCases.filter { $0.shortcut != nil }) { section in
                Button(section.title) { model?.select(section) }
                    .keyboardShortcut(section.shortcut!)
            }
            Divider()
            sideList(.quotes, "2")
            sideList(.sites, "5")
            Button("Cestino") { model?.select(.cestino) }
                .keyboardShortcut(.delete, modifiers: [.command, .shift])
        }
        CommandMenu("Amministrazione") {
            ForEach(AppSection.allCases.filter { $0.group == .admin }) { section in
                Button(section.title) { model?.select(section) }
            }
            .disabled(model?.isAdmin != true)
        }
        CommandMenu("Strumenti") {
            Button("Statistiche") { model?.select(.statistiche) }
            Button("Archivio comunicazioni") {
                model?.select(.comunicazioni)
                model?.letters.showArchive = true
            }
        }
    }

    private func openSettings(_ section: SettingsSection) {
        SettingsState.shared.section = section
        openWindow(id: SettingsState.windowID)
    }

    private func openHelp(_ tab: HelpTab) {
        SettingsState.shared.helpTab = tab
        // Dalla finestra delle Impostazioni vale la pagina di prima.
        if let page = model?.currentPage { SettingsState.shared.helpFrom = page }
        openSettings(.help)
    }

    /// Un lavoro extra non si duplica: se ne crea un altro.
    private var isOnMainQuote: Bool {
        guard case .quote(let id) = model?.selection else { return false }
        return model?.quote(id)?.isExtra == false
    }

    private func sideList(_ list: SideList, _ key: KeyEquivalent) -> some View {
        Button(model?.sideList == list ? "Torna al menu laterale" : "\(list.label) nel menu laterale") {
            model?.sideList = model?.sideList == list ? nil : list
        }
        .keyboardShortcut(key, modifiers: [.command, .shift])
    }
}
