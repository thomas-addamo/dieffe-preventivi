import SwiftUI

/// Le pagine delle Impostazioni: gli stessi gruppi di oggi (`ImpostazioniClient.tsx`).
enum SettingsSection: String, CaseIterable, Identifiable {
    case account, notifications, appearance, writing
    case company, quotes, email, numbering, team
    case help, news, about
    var id: String { rawValue }

    enum Group: String, CaseIterable, Identifiable {
        case personal = "Personali", company = "Azienda", app = "App"
        var id: String { rawValue }
    }

    var group: Group {
        switch self {
        case .account, .notifications, .appearance, .writing: .personal
        case .company, .quotes, .email, .numbering, .team: .company
        case .help, .news, .about: .app
        }
    }

    var title: String {
        switch self {
        case .account: "Profilo"
        case .notifications: "Notifiche"
        case .appearance: "Aspetto"
        case .writing: "Assistenza alla scrittura"
        case .company: "Dati azienda"
        case .quotes: "Preventivi"
        case .email: "Email"
        case .numbering: "Numerazione"
        case .team: "Team e assistente"
        case .help: "Aiuto"
        case .news: "Novità"
        case .about: "Informazioni"
        }
    }

    var symbol: String {
        switch self {
        case .account: "person.crop.circle"
        case .notifications: "bell"
        case .appearance: "circle.lefthalf.filled"
        case .writing: "character.cursor.ibeam"
        case .company: "building.2"
        case .quotes: "doc.text"
        case .email: "envelope"
        case .numbering: "number"
        case .team: "person.2"
        case .help: "questionmark.circle"
        case .news: "sparkles"
        case .about: "info.circle"
        }
    }
}

/// Pagina aperta e modifiche all'azienda non ancora salvate: restano anche
/// cambiando pagina o chiudendo la finestra.
@Observable
@MainActor
final class SettingsState {
    static let shared = SettingsState()
    static let windowID = "settings"
    var section = SettingsSection.account
    var draft: CompanySettings?
    var helpTab = HelpTab.assistant
    /// La pagina da cui si è chiesto aiuto: l'amministratore la riceve insieme al messaggio.
    var helpFrom: (title: String, link: String)?
    var helpChat: [HelpMessage] = []
}

struct SettingsWindow: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Bindable private var state = SettingsState.shared
    private let store = DataStore.shared
    @State private var toast: String?

    private var user: UserRecord { store.user(store.viewedUserID) ?? store.me }
    private var isAdmin: Bool { user.role == .admin }
    private var section: SettingsSection { isAdmin || state.section.group != .company ? state.section : .account }

    private var showsSaveBar: Bool { section.group == .company && state.draft != nil }

    /// Quello che si vede: le modifiche in corso, o i dati salvati.
    private var company: Binding<CompanySettings> {
        Binding { state.draft ?? store.company } set: { state.draft = $0 == store.company ? nil : $0 }
    }

    var body: some View {
        if Account.shared.state == .ready {
            window
        } else {
            ContentUnavailableView("Prima accedi", systemImage: "lock", description: Text("Le Impostazioni si aprono dopo l'accesso."))
                .frame(minWidth: 740, minHeight: 500)
                .background(NoTabs())
        }
    }

    private var window: some View {
        NavigationSplitView {
            List(selection: Binding<SettingsSection?> { section } set: { if let new = $0 { state.section = new } }) {
                ForEach(SettingsSection.Group.allCases.filter { isAdmin || $0 != .company }) { group in
                    // Le modifiche in sospeso si ricordano anche dalle altre pagine.
                    Section(group == .company && state.draft != nil ? "Azienda · da salvare" : group.rawValue) {
                        ForEach(SettingsSection.allCases.filter { $0.group == group }) { item in
                            Label(item.title, systemImage: item.symbol).font(.df(.footnote)).tag(item)
                        }
                    }
                }
            }
            .environment(\.sidebarRowSize, .medium)
            .frame(minWidth: 210)
            .toolbar(removing: .sidebarToggle)
            .navigationSplitViewColumnWidth(min: 210, ideal: 218, max: 270)
        } detail: {
            page
                .id(Account.shared.visit)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .safeAreaBar(edge: .bottom, spacing: 0) {
                    if showsSaveBar { saveBar.transition(.move(edge: .bottom).combined(with: .opacity)) }
                }
                .animation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion), value: showsSaveBar)
                .toast($toast)
                .navigationTitle(section.title)
        }
        .frame(minWidth: 740, minHeight: 500)
        .buttonBorderShape(.capsule)
        .environment(\.compactText, true)
        .appNotice()
        .background(NoTabs())
    }

    @ViewBuilder
    private var page: some View {
        switch section {
        case .account: AccountPage(user: user, isViewing: store.viewedUserID != nil) { toast = $0 }
        case .notifications: NotificationsPage()
        case .appearance: AppearancePage()
        case .writing: WritingPage()
        case .company: CompanyPage(company: company)
        case .quotes: QuoteDefaultsPage(company: company)
        case .email: EmailPage(company: company)
        case .numbering: NumberingPage(company: company) { toast = $0 }
        case .team: TeamPage(company: company)
        case .help: HelpPage(user: user) { toast = $0 }
        case .news: NewsPage()
        case .about: AboutPage()
        }
    }

    private var saveBar: some View {
        let draft = state.draft ?? store.company
        return HStack(spacing: 10) {
            Label(draft.isValid ? "Modifiche da salvare" : draft.nameError ?? draft.emailError ?? draft.senderError ?? "",
                  systemImage: draft.isValid ? "pencil.circle" : "exclamationmark.circle.fill")
                .font(.df(.footnote))
                .foregroundStyle(draft.isValid ? AnyShapeStyle(.secondary) : AnyShapeStyle(.red))
            Spacer(minLength: 12)
            Button("Annulla") { state.draft = nil }.buttonStyle(.glass)
            Button("Salva impostazioni", action: save)
                .buttonStyle(.glassProminent)
                .keyboardShortcut("s")
                .disabled(!draft.isValid)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 12)
    }

    private func save() {
        guard var draft = state.draft, draft.isValid, store.allowsWriting() else { return }
        draft.name = draft.name.trimmingCharacters(in: .whitespaces)
        store.saveCompany(draft)
        state.draft = nil
        toast = "Impostazioni salvate"
    }
}

/// Le Impostazioni restano una finestra a sé, mai una scheda accanto ai preventivi.
private struct NoTabs: NSViewRepresentable {
    final class Probe: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            window?.tabbingMode = .disallowed
        }
    }

    func makeNSView(context: Context) -> Probe { Probe() }
    func updateNSView(_ view: Probe, context: Context) {}
}

/// Il contenuto di ogni pagina: gruppi del Mac, con il testo grande dell'app.
struct SettingsForm<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        Form { content }
            .formStyle(.grouped)
            .font(.df(.footnote))
            .scrollContentBackground(.hidden)
            .background(Theme.pageFill)
    }
}

/// Spiegazione sotto un gruppo.
struct SettingsNote: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text).font(.df(.caption2)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
