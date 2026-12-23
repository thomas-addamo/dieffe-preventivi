import QuickLook
import SwiftUI
import WebKit

/// Tab bar nativa (Liquid Glass): Home, Clienti, Cantieri (se attiva), Impostazioni; il resto è nel
/// menu laterale (D2, SideMenu.swift). Il nuovo
/// preventivo si crea dal ＋ blu in alto nella Home.
/// L'editor dei preventivi si apre a tutto schermo; il Profilo in un foglio.
struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    private let launch = LaunchCountdown.shared

    /// L'annuncio di Dieffe 5 aspetta che si sia dentro e che sopra non ci sia altro.
    private var canShowLaunch: Bool {
        scenePhase == .active && model.currentUser != nil && !model.needsLogin && !model.lock.isLocked
            && model.editor == nil && model.menuPage == nil && model.survey == nil && model.whatsNew == nil
    }

    var body: some View {
        @Bindable var model = model

        TabView(selection: Binding(get: { model.selectedTab }, set: { model.select($0) })) {
            Tab(AppTab.home.title, systemImage: AppTab.home.symbol, value: AppTab.home) {
                HomeView()
            }
            Tab(AppTab.clienti.title, systemImage: AppTab.clienti.symbol, value: AppTab.clienti) {
                ClientsView()
            }
            if model.sitesEnabled {
                Tab(AppTab.cantieri.title, systemImage: AppTab.cantieri.symbol, value: AppTab.cantieri) {
                    SitesTab()
                }
            }
            Tab(AppTab.impostazioni.title, systemImage: AppTab.impostazioni.symbol, value: AppTab.impostazioni) {
                NavigationStack(path: $model.settingsPath) {
                    ProfileView().sideMenuButton()
                }
            }
        }
        .tabBarMinimizeBehavior(.never)
        // D2: "Altro" non è più una scheda ma il menu laterale (gesto dal bordo o ☰).
        .sideMenu()
        .sheet(isPresented: $model.showNewQuote, onDismiss: model.openPendingQuote) {
            NewQuoteView()
        }
        .sheet(isPresented: $model.showImport, onDismiss: model.openPendingQuote) {
            ImportQuoteView()
        }
        // Con una pagina del menu aperta, l'editor lo presenta quella pagina (MenuPageScreen).
        .fullScreenCover(item: Binding(get: { model.menuPage == nil && model.survey == nil ? model.editor : nil }, set: { model.editor = $0 }),
                         onDismiss: model.closeEditor) { session in
            EditorCover(session: session)
        }
        .fullScreenCover(item: $model.menuPage) { page in
            MenuPageScreen(page: page)
        }
        // Sopralluogo con IA vocale (D1, solo iPhone): finito, si apre il preventivo creato.
        .fullScreenCover(item: $model.survey, onDismiss: model.openPendingQuote) { context in
            SurveyView(context: context)
        }
        .sheet(item: Binding(get: { launch.show == nil ? model.whatsNew : nil }, set: { model.whatsNew = $0 }), onDismiss: { WhatsNew.markSeen() }) { entry in
            WhatsNewView(entry: entry)
        }
        .sheet(isPresented: $model.showNotifications) {
            NotificationsView()
        }
        .sheet(isPresented: $model.showProfile) {
            NavigationStack {
                ProfileView(inSheet: true)
            }
        }
        .appMessages(active: model.editor == nil && model.menuPage == nil)
        .sheet(isPresented: $model.showSettings) {
            SettingsView()
                .presentationDetents([.medium, .large])
        }
        .overlay {
            if model.needsLogin {
                LoginView()
                    .transition(.opacity)
            }
        }
        .overlay {
            if let kind = launch.show {
                LaunchShow(kind: kind)
                    .transition(.asymmetric(insertion: .opacity, removal: .identity))
            }
        }
        .overlay {
            if model.lock.isLocked {
                LockView()
                    .transition(.opacity)
            } else if scenePhase != .active {
                // Nel selettore app non si vedono importi e clienti.
                PrivacyCover()
            }
        }
        .animation(.easeInOut(duration: 0.25), value: model.lock.isLocked)
        .animation(.easeInOut(duration: 0.25), value: model.needsLogin)
        .animation(.easeInOut(duration: 0.4), value: launch.show != nil)
        .onChange(of: canShowLaunch, initial: true) { _, canShow in
            if canShow { launch.showFirstTime() }
        }
        .task { await launch.refresh() }
        .onChange(of: scenePhase) { _, phase in
            model.lock.scenePhaseChanged(phase)
            if phase != .inactive { LocalNotifier.shared.scenePhaseChanged(active: phase == .active) }
        }
        .task(id: model.dataVersion) {
            // Utente e permessi servono a tutte le schermate, non solo alla Home.
            #if DEBUG
            // -DieffeDropWebSession YES: simula il cookie web perso (iPhone senza pagine web aperte).
            if UserDefaults.standard.bool(forKey: "DieffeDropWebSession") {
                let store = WKWebsiteDataStore.default().httpCookieStore
                for cookie in await store.allCookies() where cookie.name == SessionStore.cookieName {
                    await store.deleteCookie(cookie)
                }
            }
            #endif
            await APIClient.shared.restoreSession()
            await model.home.load()
            if model.whatsNew == nil, model.currentUser != nil, let entry = await WhatsNew.pending() {
                model.whatsNew = entry
            }
            if let unread = model.home.data?.unreadNotifications { await AppModel.setBadge(unread) }
            if let start = PreviewOptions.startQuote, model.editor == nil {
                let quotes = model.home.data?.quotes ?? []
                let id = start == "first" ? quotes.first?.id : quotes.first { $0.code == start }?.id ?? start
                if let id { model.openQuote(id) }
            }
        }
        .task {
            LocalNotifier.shared.start()
            LocalNotifier.shared.scenePhaseChanged(active: true)
        }
        .task {
            #if DEBUG
            if UserDefaults.standard.bool(forKey: "DieffeKeychainTest") { SelfTest.runKeychainTest() }
            if SelfTest.isRequested { await SelfTest.run(app: model) }
            if SelfTest.signatureTestRequested { await SelfTest.runSignatureTest(app: model) }
            if SelfTest.whatsNewTestRequested { await SelfTest.runWhatsNewTest() }
            if SelfTest.liveTestRequested { SelfTest.runLiveTest() }
            if SelfTest.notificationTestRequested { await SelfTest.runNotificationTest(app: model) }
            #endif
        }
    }
}

/// L'editor a tutto schermo: nativo, o il sito ("Apri nel sito").
struct EditorCover: View {
    let session: EditorSession

    var body: some View {
        Group {
            if let page = session.page {
                QuoteEditorScreen(page: page)
            } else {
                QuoteEditorView(quoteID: session.quoteID)
            }
        }
        .appMessages(active: true)
    }
}

/// Editor del preventivo del sito ("Apri nel sito") a tutto schermo: la sua
/// freccia "indietro" porta alla dashboard, e l'app chiude l'editor (vedi AppModel.route).
private struct QuoteEditorScreen: View {
    let page: WebPageModel

    var body: some View {
        WebPageView(page: page)
            .background(Color(.systemBackground))
    }
}

extension View {
    /// Quick Look e avvisi: presentati dalla vista in primo piano (l'editor a
    /// tutto schermo o la tab bar), altrimenti iOS non li mostrerebbe.
    func appMessages(active: Bool) -> some View {
        modifier(AppMessages(active: active))
    }
}

private struct AppMessages: ViewModifier {
    @Environment(AppModel.self) private var model
    let active: Bool

    func body(content: Content) -> some View {
        content
            .quickLookPreview(Binding(
                get: { active ? model.previewURL : nil },
                set: { model.previewURL = $0 }
            ))
            .alert("Dieffe Preventivi", isPresented: Binding(
                get: { active && model.lastError != nil },
                set: { if !$0 { model.lastError = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(model.lastError ?? "")
            }
    }
}

private struct PrivacyCover: View {
    var body: some View {
        ZStack {
            Rectangle().fill(.regularMaterial)
            Image("Logo")
                .resizable()
                .scaledToFit()
                .frame(width: 84, height: 84)
        }
        .ignoresSafeArea()
    }
}
