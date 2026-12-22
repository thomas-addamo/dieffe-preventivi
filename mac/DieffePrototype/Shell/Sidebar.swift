import SwiftUI

// MARK: - Griglia della barra laterale

/// Tutte le misure della barra laterale in un posto solo. Le righe dell'elenco
/// sono di sistema (selezione, tastiera, VoiceOver, «Dimensione icone barra
/// laterale» di Impostazioni); intestazione e piede sono nostri e usano le
/// stesse colonne, misurate sulle righe di sistema di macOS 27:
///
///     |←10→|  evidenziazione (rientro di sistema)                    |←10→|
///     |←── 16 ──→[ icona 20 ]←8→ testo …                    badge ←20→|
///                ↑ colonna icone, centro a 26        ↑ colonna testo a 44
///
/// Misurate con lo zoom sulle righe di sistema (2026-12-21): testo a 44 pt,
/// centro delle icone a 26 pt, bordo destro dei contatori a 20 pt dal bordo.
enum SidebarMetrics {
    /// Rientro dell'evidenziazione dai bordi della barra (lo stesso delle righe di sistema).
    static let highlightInset: CGFloat = 10
    /// Bordo sinistro della colonna delle icone.
    static let iconLeading: CGFloat = 16
    /// Larghezza della colonna delle icone: ogni simbolo è centrato qui dentro.
    static let iconColumn: CGFloat = 20
    static let iconTextSpacing: CGFloat = 8
    /// Bordo sinistro della colonna del testo.
    static var textLeading: CGFloat { iconLeading + iconColumn + iconTextSpacing }
    /// Spazio a destra per contatori, scorciatoie e frecce (allineato ai badge di sistema).
    static let trailing: CGFloat = 20
    /// Corpo delle icone: con la colonna da 20 pt i simboli hanno tutti lo stesso peso.
    static let iconPointSize: CGFloat = 14
    static let rowHeight: CGFloat = 32
    /// Raggio delle evidenziazioni nostre (passaggio del puntatore, scheda utente),
    /// uguale a quello delle righe di sistema.
    static let highlightRadius: CGFloat = 8
}

// MARK: - Barra laterale

/// Barra laterale (PROGETTO.md §3.1).
///
/// In cima (fissi): marchio Dieffe, «Nuovo preventivo».
/// Elenco (scorre): sezioni di lavoro · Strumenti · Recenti · Amministrazione (chiusa).
/// In fondo (fisso): la scheda dell'utente.
///
/// La freccia accanto a «Preventivi» e a «Cantieri» fa scorrere via il menu e
/// porta dentro il loro elenco (`SidebarQuotes`, `SidebarSites`). Il menu resta vivo fuori vista,
/// così tornando indietro è come lo si era lasciato.
struct Sidebar: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var width = Theme.sidebarWidth.ideal
    /// Fuori vista del tutto: solo allora il menu si spegne (Tab non ci entra).
    @State private var menuIsAway = false
    /// Cresce a ogni ritorno dall'elenco: il menu riprende la tastiera.
    @State private var returns = 0

    var body: some View {
        let isOpen = model.sideList != nil

        ZStack {
            SidebarMenu(returns: returns)
                .disabled(menuIsAway)
                .accessibilityHidden(isOpen)
                .allowsHitTesting(!isOpen)
                .offset(x: isOpen && !reduceMotion ? -width : 0)
                .opacity(isOpen && reduceMotion ? 0 : 1)
            if let list = model.sideList {
                Group {
                    switch list {
                    case .quotes: SidebarQuotes(close: closeList)
                    case .sites: SidebarSites(close: closeList)
                    }
                }
                .transition(reduceMotion ? .opacity : .move(edge: .trailing))
            }
        }
        .animation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion), value: model.sideList)
        .clipShape(ColumnClip())
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .safeAreaBar(edge: .bottom, spacing: 0) {
            VStack(spacing: 0) {
                ConnectionRow()
                SidebarBottom()
            }
        }
        .navigationSplitViewColumnWidth(min: Theme.sidebarWidth.min,
                                        ideal: Theme.sidebarWidth.ideal,
                                        max: Theme.sidebarWidth.max)
        .task(id: isOpen) {
            guard isOpen else { menuIsAway = false; return }
            try? await Task.sleep(for: .milliseconds(400))
            if !Task.isCancelled { menuIsAway = true }
        }
        // Dall'elenco i recenti si aggiornano solo se ci si ferma su un
        // preventivo: scorrendo con le frecce non si riempiono di passaggi.
        .task(id: model.selection) {
            guard isOpen, case .quote(let id) = model.selection else { return }
            try? await Task.sleep(for: .seconds(1))
            if !Task.isCancelled { model.openQuote(id) }
        }
    }

    private func closeList() {
        model.sideList = nil
        returns += 1
    }
}

/// Taglia ai lati (chi scorre non esce sulla pagina), non sopra e sotto, dove
/// l'elenco passa dietro alla barra della finestra.
private struct ColumnClip: Shape {
    func path(in rect: CGRect) -> Path { Path(rect.insetBy(dx: 0, dy: -400)) }
}

// MARK: - Menu

private struct SidebarMenu: View {
    @Environment(AppModel.self) private var model
    @FocusState private var focus: Bool?
    @State private var pick: KeepsFocus<Bool>.Pick?
    let returns: Int
    @AppStorage("sidebar.recentsExpanded") private var recentsExpanded = true
    @AppStorage("sidebar.adminExpanded") private var adminExpanded = false

    private var selected: SidebarItem? {
        if case .site = model.selection { .section(.cantieri) } else { model.selection }
    }

    var body: some View {
        // Dentro un cantiere resta accesa la voce «Cantieri».
        let selection = Binding { selected } set: { item in
            pick = .init(field: true)
            model.selection = item
        }

        List(selection: selection) {
            Section {
                rows(.lavoro)
            }

            Section {
                rows(.strumenti)
            } header: {
                SidebarHeader("Strumenti")
            }

            // Gruppi che si chiudono: quelli di sistema, come nel Finder e in Mail.
            // La freccia compare passando sul titolo; apertura e chiusura usano
            // la tendina animata di macOS (e rispettano «Riduci movimento»).
            // Il loro stato resta salvato tra un'apertura e l'altra dell'app.
            if !model.recentQuotes.isEmpty {
                Section(isExpanded: $recentsExpanded) {
                    ForEach(model.recentQuotes) { quote in
                        RecentQuoteRow(quote: quote)
                            .tag(SidebarItem.quote(quote.id))
                    }
                } header: {
                    SidebarHeader("Recenti")
                }
            }

            if model.isAdmin {
                Section(isExpanded: $adminExpanded) {
                    rows(.admin)
                } header: {
                    SidebarHeader("Amministrazione")
                }
            }
        }
        .listStyle(.sidebar)
        .font(.df(.body))
        .animation(Motion.smooth, value: model.recentIDs)
        .safeAreaBar(edge: .top, spacing: 0) { SidebarTop() }
        .focused($focus, equals: true)
        .modifier(KeepsFocus(focus: $focus, pick: pick))
        .task(id: returns) {
            guard returns > 0 else { return }
            try? await Task.sleep(for: .milliseconds(50))
            focus = true
        }
        .onKeyPress(.rightArrow) {
            guard case .section(let section) = selected, let list = SideList(section) else { return .ignored }
            model.sideList = list
            return .handled
        }
    }

    @ViewBuilder
    private func rows(_ group: AppSection.Group) -> some View {
        ForEach(AppSection.allCases.filter { $0.group == group }) { section in
            SectionRow(section: section,
                       badge: model.badge(for: section),
                       isSelected: selected == .section(section),
                       list: SideList(section)) { model.sideList = $0 }
                .tag(SidebarItem.section(section))
                // La voce è già accesa: il Mac non avvisa del clic, ma deve riportare all'elenco.
                .simultaneousGesture(TapGesture().onEnded {
                    guard section == .cantieri, case .site = model.selection else { return }
                    // Dopo la freccia: se il clic era suo si apre solo l'elenco e il cantiere resta lì.
                    Task { if model.sideList == nil { model.select(.cantieri) } }
                })
        }
    }
}

// MARK: - Righe dell'elenco

/// Titolo di gruppo, discreto, come le barre laterali di sistema.
private struct SidebarHeader: View {
    let title: String
    init(_ title: String) { self.title = title }

    var body: some View {
        Text(title)
            .font(.df(size: 12.5, weight: .semibold, relativeTo: .caption))
            .foregroundStyle(.secondary)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Icona di una riga, centrata nella colonna delle icone. Contorno a riposo,
/// piena quando la riga è selezionata (con il passaggio animato di SF Symbols).
private struct SidebarIcon: View {
    let symbol: String
    let isSelected: Bool

    var body: some View {
        Image(systemName: symbol)
            .symbolVariant(isSelected ? .fill : .none)
            .contentTransition(.symbolEffect(.replace))
            .font(.system(size: SidebarMetrics.iconPointSize, weight: .regular))
            .foregroundStyle(isSelected ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary))
            .frame(width: SidebarMetrics.iconColumn, height: SidebarMetrics.iconColumn)
    }
}

/// Riga di una sezione: icona, titolo, contatore di sistema a destra.
private struct SectionRow: View {
    let section: AppSection
    let badge: Int
    let isSelected: Bool
    /// Se c'è, a destra compare la freccia che apre l'elenco.
    let list: SideList?
    let open: (SideList) -> Void

    var body: some View {
        HStack(spacing: SidebarMetrics.iconTextSpacing) {
            SidebarIcon(symbol: section.symbol, isSelected: isSelected)
            Text(section.title)
                .lineLimit(1)
            if let list {
                // Qui il numero lo mettiamo noi: quello di sistema starebbe
                // sempre in fondo, dopo la freccia.
                Spacer(minLength: 0)
                HStack(spacing: 2) {
                    if badge > 0 {
                        Text(badge, format: .number)
                            .font(.system(size: 11))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                    ListArrow(help: "\(list.label) (\(list.shortcut))") { open(list) }
                }
                .padding(.trailing, -6)
            }
        }
        .badge(list == nil ? badge : 0)
        .help(section.shortcut.map { "\(section.title) (⌘\($0.character))" } ?? section.title)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(section.title)
        .accessibilityValue(badge > 0 ? "\(badge)" : "")
        .accessibilityActions {
            if let list { Button("Mostra \(list.label.lowercased())") { open(list) } }
        }
    }
}

/// Freccia in un quadratino che si accende al passaggio del puntatore.
private struct ListArrow: View {
    let help: String
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: "chevron.right")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .frame(width: 24, height: 22)
                .background(.primary.opacity(hovering ? 0.1 : 0), in: .rect(cornerRadius: 6))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .animation(Motion.reduced, value: hovering)
        .help(help)
    }
}

/// Preventivo aperto di recente: pallino del colore dello stato al posto
/// dell'icona (un solo tocco di colore, non un'icona colorata per riga).
private struct RecentQuoteRow: View {
    @Environment(AppModel.self) private var model
    let quote: QuoteSummary

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: SidebarMetrics.iconTextSpacing) {
            StatusDot(status: quote.status)
            Text(quote.title)
                .lineLimit(1)
                .truncationMode(.tail)
        }
        .help("\(quote.code) · \(quote.title)\n\(quote.clientName ?? "") · \(quote.status.label)")
        .accessibilityLabel("\(quote.title), \(quote.status.label)")
        .contextMenu {
            SidebarQuoteMenu(quote: quote)
            Divider()
            Button("Rimuovi dai recenti", systemImage: "minus.circle") {
                model.removeFromRecents(quote.id)
            }
        }
    }
}

// MARK: - In cima

/// Marchio e «Nuovo preventivo», fissi sopra l'elenco. Sotto i semafori: la
/// barra degli strumenti di sistema occupa già quello spazio.
private struct SidebarTop: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            brand
            newQuote
        }
        .padding(.top, 2)
        .padding(.bottom, 8)
    }

    /// Logo nella colonna delle icone (24 pt, centrato sulla colonna da 20),
    /// «Dieffe» con le grazie nella colonna del testo.
    private var brand: some View {
        HStack(spacing: 0) {
            Image("Logo")
                .resizable()
                .scaledToFit()
                .frame(width: 24, height: 24)
                .frame(width: SidebarMetrics.iconColumn)
                .padding(.leading, SidebarMetrics.iconLeading)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: -1) {
                Text("Dieffe")
                    .font(.dfSerif(size: 19, weight: .semibold))
                Text("Ristrutturazioni")
                    .font(.df(size: 12, relativeTo: .caption))
                    .foregroundStyle(.secondary)
            }
            .padding(.leading, SidebarMetrics.iconTextSpacing)
            Spacer(minLength: 0)
        }
        .frame(height: 40)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Dieffe Ristrutturazioni")
        .accessibilityAddTraits(.isHeader)
    }

    /// Azione principale con l'aspetto di una riga, così resta nella griglia:
    /// cerchio pieno del colore d'accento nella colonna delle icone, ⌘N a destra.
    private var newQuote: some View {
        SidebarActionRow(help: "Nuovo preventivo (⌘N)") {
            model.quoteSheet = .new()
        } icon: {
            Image(systemName: "plus")
                .font(.system(size: 10.5, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 20, height: 20)
                .background(Color.accentColor.gradient, in: Circle())
        } title: {
            Text("Nuovo preventivo")
                .font(.df(.body).weight(.medium))
        } trailing: {
            Text("⌘N")
                .font(.df(.caption))
                .foregroundStyle(.tertiary)
        }
    }
}

/// Riga d'azione fuori dall'elenco (non selezionabile): stessa griglia e
/// stessa evidenziazione delle righe di sistema, al passaggio e alla pressione.
struct SidebarActionRow<Icon: View, Title: View, Trailing: View>: View {
    var help: String
    var action: () -> Void
    @ViewBuilder var icon: Icon
    @ViewBuilder var title: Title
    @ViewBuilder var trailing: Trailing

    var body: some View {
        Button(action: action) {
            // Con la barra stretta la scorciatoia lascia il posto al titolo intero.
            ViewThatFits(in: .horizontal) {
                content(showsTrailing: true)
                content(showsTrailing: false)
            }
            .padding(.leading, SidebarMetrics.iconLeading - SidebarMetrics.highlightInset)
            .padding(.trailing, SidebarMetrics.trailing - SidebarMetrics.highlightInset)
            .frame(height: SidebarMetrics.rowHeight)
            .contentShape(.rect(cornerRadius: SidebarMetrics.highlightRadius))
        }
        .buttonStyle(SidebarRowButtonStyle())
        .padding(.horizontal, SidebarMetrics.highlightInset)
        .help(help)
    }

    private func content(showsTrailing: Bool) -> some View {
        HStack(spacing: SidebarMetrics.iconTextSpacing) {
            icon.frame(width: SidebarMetrics.iconColumn)
            title.lineLimit(1).fixedSize()
            Spacer(minLength: 4)
            if showsTrailing { trailing.fixedSize() }
        }
    }
}

/// Evidenziazione al passaggio del puntatore e alla pressione, con la molla `snappy`.
private struct SidebarRowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        SidebarRowHighlight(isPressed: configuration.isPressed) { configuration.label }
    }
}

private struct SidebarRowHighlight<Content: View>: View {
    var isPressed: Bool
    @ViewBuilder var content: Content
    @State private var hovering = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        content
            .background {
                RoundedRectangle(cornerRadius: SidebarMetrics.highlightRadius)
                    .fill(.primary.opacity(isPressed ? 0.11 : hovering ? 0.06 : 0))
            }
            .onHover { hovering = $0 }
            .animation(Motion.resolve(Motion.snappy, reduceMotion: reduceMotion), value: hovering)
            .animation(Motion.resolve(Motion.snappy, reduceMotion: reduceMotion), value: isPressed)
    }
}

// MARK: - In fondo

/// La scheda dell'utente, fissa in fondo: avatar nella colonna delle icone,
/// nome e ruolo nella colonna del testo, menu dell'account al clic.
private struct SidebarBottom: View {
    @Environment(AppModel.self) private var model
    @State private var hovering = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.openWindow) private var openWindow
    @State private var isLeaving = false

    var body: some View {
        Menu {
            Button("Profilo", systemImage: "person.crop.circle") { openSettings(.account) }
            Button("Impostazioni…", systemImage: "gearshape") { openSettings(nil) }
            Button("Aiuto", systemImage: "questionmark.circle") { openHelp() }
            Button("Novità", systemImage: "sparkles") { openSettings(.news) }
            Divider()
            AppearancePicker().pickerStyle(.menu)
            Divider()
            Button("Esci…", systemImage: "rectangle.portrait.and.arrow.right") { isLeaving = true }
        } label: {
            HStack(spacing: SidebarMetrics.iconTextSpacing) {
                Text(initials)
                    .font(.df(size: 11, weight: .semibold, relativeTo: .caption))
                    .foregroundStyle(.white)
                    .frame(width: 26, height: 26)
                    .background(Color.accentColor.gradient, in: Circle())
                    .frame(width: SidebarMetrics.iconColumn)
                VStack(alignment: .leading, spacing: 0) {
                    Text(model.userName)
                        .font(.df(.body).weight(.medium))
                        .lineLimit(1)
                    // Nelle versioni di prova si deve sempre sapere quali dati si hanno davanti.
                    Text(DataSource.canChoose ? Account.shared.source.label : model.userRole)
                        .font(.df(size: 12, relativeTo: .caption))
                        .foregroundStyle(DataSource.canChoose ? AnyShapeStyle(Theme.extraInk) : AnyShapeStyle(.secondary))
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.leading, SidebarMetrics.iconLeading - SidebarMetrics.highlightInset)
            .padding(.trailing, SidebarMetrics.trailing - SidebarMetrics.highlightInset)
            .frame(height: 44)
            .contentShape(.rect(cornerRadius: SidebarMetrics.highlightRadius))
            .background {
                RoundedRectangle(cornerRadius: SidebarMetrics.highlightRadius)
                    .fill(.primary.opacity(hovering ? 0.06 : 0))
            }
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .onHover { hovering = $0 }
        .animation(Motion.resolve(Motion.snappy, reduceMotion: reduceMotion), value: hovering)
        .padding(.horizontal, SidebarMetrics.highlightInset)
        .padding(.top, 4)
        .padding(.bottom, 8)
        .help("Account, impostazioni e aspetto")
        .accessibilityLabel("\(model.userName), \(model.userRole). Menu dell'account")
        .alert("Uscire dall'account?", isPresented: $isLeaving) {
            Button("Esci") { Account.shared.logout() }
            Button("Annulla", role: .cancel) {}
        } message: {
            Text("Per rientrare serviranno email e password. I tuoi dati restano sul server.")
        }
    }

    private func openHelp() {
        SettingsState.shared.helpFrom = model.currentPage
        SettingsState.shared.helpTab = .assistant
        openSettings(.help)
    }

    private func openSettings(_ section: SettingsSection?) {
        if let section { SettingsState.shared.section = section }
        openWindow(id: SettingsState.windowID)
    }

    private var initials: String {
        model.userName.split(separator: " ").prefix(2).compactMap(\.first).map(String.init).joined()
    }
}
