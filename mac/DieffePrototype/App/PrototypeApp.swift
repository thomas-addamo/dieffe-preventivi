import SwiftUI

/// Prototipo dell'app Mac nativa (DF-023): dati finti, nessuna chiamata al server.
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
    }
}

/// Una finestra: il suo stato (selezione) e i dati condivisi.
struct MainWindow: View {
    @State private var model: AppModel

    init(open id: String?) {
        _model = State(initialValue: AppModel(open: id))
    }

    var body: some View {
        RootView()
            .environment(model)
            .focusedSceneValue(\.appModel, model)
            // Pulsanti a capsula ovunque; per le tendine vedi `roundPopover`.
            .buttonBorderShape(.capsule)
            .background(WindowTabbing { model.tabExits += 1 })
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
        CommandGroup(replacing: .newItem) {
            Button("Nuovo preventivo") { model?.showNewQuote = true }
                .keyboardShortcut("n")
            Button("Nuovo lavoro extra…") { model?.startNewExtra() }
                .keyboardShortcut("n", modifiers: [.command, .shift])
            Button("Nuovo cliente…") { model?.startNewClient() }
            Button("Nuova voce di listino…") { model?.startNewPrice() }
            Button("Nuova comunicazione") { model?.startNewLetter() }
                .keyboardShortcut("n", modifiers: [.command, .option])
            Button("Nuovo utente…") { model?.startNewUser() }.disabled(model?.isAdmin != true)
            Button("Nuova scheda") { openWindow(id: "main") }
                .keyboardShortcut("t")
        }
        SidebarCommands()
        CommandGroup(before: .sidebar) {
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
            Button("Riordina il listino ora") { model?.startPriceTask(.tidy) }
            Button("Ricerca IA nel listino") { model?.startPriceTask(.ask) }
            Divider()
            Button("Statistiche") { model?.select(.statistiche) }
            Button("Archivio comunicazioni") {
                model?.select(.comunicazioni)
                model?.letters.showArchive = true
            }
        }
    }

    private func sideList(_ list: SideList, _ key: KeyEquivalent) -> some View {
        Button(model?.sideList == list ? "Torna al menu laterale" : "\(list.label) nel menu laterale") {
            model?.sideList = model?.sideList == list ? nil : list
        }
        .keyboardShortcut(key, modifiers: [.command, .shift])
    }
}
