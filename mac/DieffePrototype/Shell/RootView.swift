import SwiftUI

/// La finestra (PROGETTO.md §3): barra laterale in vetro + contenuto su fondo pieno.
struct RootView: View {
    @Environment(AppModel.self) private var model
    @State private var columns: NavigationSplitViewVisibility = .all

    var body: some View {
        @Bindable var model = model

        NavigationSplitView(columnVisibility: $columns) {
            Sidebar()
        } detail: {
            NavigationStack {
                Group {
                    if case .quote(let id) = model.selection, let editor = model.store.editor(for: id) {
                        // L'editor ha la sua barra (indietro, stato, azioni, pannello).
                        QuoteEditorScreen(model: editor)
                    } else if case .site(let id) = model.selection, model.store.siteEntry(id) != nil {
                        SiteScreen(id: id)
                    } else {
                        SectionScreen(item: model.selection ?? .section(.home))
                    }
                }
                .id(model.selection) // ogni sezione rientra con la sua animazione
            }
            .modifier(IncomingNotice())
            .safeAreaBar(edge: .bottom) {
                if let user = model.store.user(model.store.viewedUserID) { ViewingAsBar(user: user) }
            }
        }
        .navigationSplitViewStyle(.balanced)
        .onChange(of: model.sideList) { _, list in if list != nil, columns == .detailOnly { columns = .all } }
        // Le pagine di Amministrazione non restano aperte a chi non è amministratore.
        .onChange(of: model.isAdmin) { _, isAdmin in if !isAdmin, model.currentSection.group == .admin { model.select(.home) } }
        .searchable(text: $model.searchText, placement: .toolbar, prompt: searchPrompt)
        .sheet(item: $model.quoteSheet) { sheet in
            switch sheet {
            case .new(let client): NewQuoteSheet(client: client)
            case .importFile: ImportQuoteSheet()
            case .duplicate(let id): DuplicateQuoteSheet(id: id)
            }
        }
        .sheet(isPresented: $model.showNewExtra) { NewExtraSheet() }
        .sheet(item: $model.priceSheet) { PriceSheetView(sheet: $0) }
        .sheet(item: $model.clientSheet) { ClientSheet(start: $0.start) }
    }

    private var searchPrompt: String {
        switch model.currentSection {
        case .listino: "Cerca nel listino"
        case .cestino: "Cerca nel cestino"
        case .utenti: "Cerca un utente"
        case .sessioni: "Cerca una sessione"
        case .audit: "Cerca nel registro"
        default: "Cerca preventivi, clienti, cantieri"
        }
    }
}

/// Una sezione: titolo e sottotitolo nella barra, comandi comuni, contenuto.
struct SectionScreen: View {
    @Environment(AppModel.self) private var model
    let item: SidebarItem

    private var section: AppSection { item.section }

    private var title: String {
        return section.title
    }

    private var subtitle: String {
        return model.subtitle(for: section)
    }

    var body: some View {
        @Bindable var model = model

        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.pageFill)
            .navigationTitle(title)
            .navigationSubtitle(subtitle)
            .toolbar { PageToolbar() }
    }

    @ViewBuilder
    private var content: some View {
        if item == .section(.home) {
            HomeScreen()
        } else if item == .section(.preventivi) {
            QuotesScreen()
        } else if item == .section(.extra) {
            ExtrasScreen()
        } else if item == .section(.clienti) {
            ClientsScreen()
        } else if section == .cantieri {
            SitesScreen()
        } else if item == .section(.listino) {
            PricesScreen()
        } else if item == .section(.comunicazioni) {
            LettersScreen()
        } else if item == .section(.statistiche) {
            StatsScreen()
        } else if item == .section(.cestino) {
            TrashScreen()
        } else if item == .section(.utenti) {
            UsersScreen()
        } else if item == .section(.sessioni) {
            SessionsScreen()
        } else if item == .section(.audit) {
            AuditScreen()
        } else if item == .section(.notifica) {
            NotifyScreen()
        } else {
            // Le altre schermate arrivano nei passi successivi del prototipo.
            ComingSoonView(title: title, symbol: item == .section(section) ? section.symbol : "doc.text")
                .pageEntrance()
        }
    }
}

/// Comandi a destra nella barra, raggruppati nelle capsule di vetro di sistema.
struct PageToolbar: ToolbarContent {
    @Environment(AppModel.self) private var model

    var body: some ToolbarContent {
        @Bindable var model = model

        // Un solo gruppo = una sola capsula di vetro (come i comandi dell'app Note).
        ToolbarItemGroup(placement: .primaryAction) {
            Button {
                model.showNotifications.toggle()
            } label: {
                Label("Notifiche", systemImage: "bell")
                    .symbolEffect(.wiggle, options: .nonRepeating, value: model.showNotifications)
            }
            .badge(model.store.unreadCount)
            .help("Notifiche")
            .roundPopover(isPresented: $model.showNotifications) {
                NotificationsPanel()
            }

            AppearanceMenu()
        }
        .visibilityPriority(.high)
    }
}

/// Segnaposto di una sezione non ancora disegnata nel prototipo.
private struct ComingSoonView: View {
    let title: String
    let symbol: String

    var body: some View {
        ContentUnavailableView {
            Label {
                Text(title)
                    .font(.dfSerif(size: 26))
                    .multilineTextAlignment(.center)
            } icon: {
                Image(systemName: symbol)
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(Color.accentColor)
            }
        } description: {
            Text("Questa schermata arriva nei prossimi passi del prototipo.")
                .font(.df(.body))
        }
    }
}
