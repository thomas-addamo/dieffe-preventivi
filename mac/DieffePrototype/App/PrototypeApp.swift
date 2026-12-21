import SwiftUI

/// Prototipo dell'app Mac nativa (DF-023): dati finti, nessuna chiamata al server.
@main
struct PrototypeApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        WindowGroup("Dieffe", id: "main") {
            RootView()
                .environment(model)
                .preferredColorScheme(Self.forcedScheme)
                .frame(minWidth: Theme.windowMin.width, minHeight: Theme.windowMin.height)
        }
        .defaultSize(Theme.windowDefault)
        .windowResizability(.contentMinSize)
        .windowToolbarStyle(.unified)
        .commands { AppCommands(model: model) }
    }

    /// Per gli screenshot: -DieffeAppearance dark | light
    private static var forcedScheme: ColorScheme? {
        switch UserDefaults.standard.string(forKey: "DieffeAppearance") {
        case "dark": .dark
        case "light": .light
        default: nil
        }
    }
}

/// Barra dei menu: le stesse voci e scorciatoie dell'app di oggi (electron/menu.ts).
struct AppCommands: Commands {
    let model: AppModel

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("Nuovo preventivo") { model.showNewQuote = true }
                .keyboardShortcut("n")
        }
        SidebarCommands()
        InspectorCommands()
        ToolbarCommands()
        CommandMenu("Vai") {
            ForEach(AppSection.allCases.filter { $0.shortcut != nil }) { section in
                Button(section.title) { model.selection = section }
                    .keyboardShortcut(section.shortcut!)
            }
            Divider()
            Button("Cestino") { model.selection = .cestino }
                .keyboardShortcut(.delete, modifiers: [.command, .shift])
        }
    }
}
