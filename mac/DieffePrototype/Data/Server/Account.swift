import SwiftUI

/// Chi sta usando l'app e a che punto è l'accesso. Le finestre mostrano la pagina di
/// accesso finché non è `ready`.
@Observable
@MainActor
final class Account {
    static let shared = Account()

    enum State: Equatable { case loading, signedOut, newPassword, ready, failed(String) }

    private(set) var state = State.loading
    private(set) var source = DataSource.saved
    /// Cambia a ogni accesso: le finestre ripartono da capo con i dati nuovi.
    private(set) var visit = 0
    /// Un avviso che vale per tutta l'app (di solito: una modifica non salvata).
    var notice: String?
    /// La password appena usata per entrare, se il server chiede di cambiarla subito.
    @ObservationIgnored private var firstPassword: String?

    var isLive: Bool { source.isLive }

    func start() {
        guard state == .loading else { return }
        Server.shared.onUnauthorized = { [weak self] in self?.sessionEnded() }
        choose(source)
    }

    /// Cambia l'origine dei dati, dalla pagina di accesso.
    func choose(_ source: DataSource) {
        self.source = source
        UserDefaults.standard.set(source.rawValue, forKey: DataSource.key)
        Server.shared.source = source
        clear()
        if !source.isLive { return enter() }
        guard Server.shared.restoreSession() else { return state = .signedOut }
        Task { await open() }
    }

    func login(email: String, password: String) async throws {
        if try await Server.shared.login(email: email, password: password) {
            firstPassword = password
            state = .newPassword
        } else {
            await open()
        }
    }

    /// Al primo accesso, o dopo che un amministratore l'ha reimpostata.
    func setFirstPassword(_ password: String) async throws {
        try await Server.shared.send("POST", "/api/auth/change-password", ["currentPassword": firstPassword, "newPassword": password])
        firstPassword = nil
        await open()
    }

    func retry() { Task { await open() } }

    /// Carica i dati e apre l'app.
    private func open() async {
        withAnimation(Motion.page) { state = .loading }
        do {
            try await DataStore.shared.loadEverything()
            enter()
        } catch is CancellationError {
            // Nel frattempo si è scelto altro: comanda quello.
        } catch ServerError.unauthorized {
            withAnimation(Motion.page) { state = .signedOut }
        } catch {
            withAnimation(Motion.page) { state = .failed(error.localizedDescription) }
        }
    }

    private func enter() {
        visit += 1
        withAnimation(Motion.page) { state = .ready }
        guard isLive else { return }
        // Le notifiche si guardano ogni due minuti, finché l'app è davanti.
        let visit = visit
        Task {
            while visit == self.visit, state == .ready {
                try? await Task.sleep(for: .seconds(120))
                if visit == self.visit, state == .ready, NSApp.isActive { await DataStore.shared.loadNotifications() }
            }
        }
    }

    /// Niente di chi è uscito resta in memoria.
    private func clear() {
        DataStore.shared.reset()
        SettingsState.shared.draft = nil
        SettingsState.shared.helpChat = []
        SettingsState.shared.helpFrom = nil
        AppLock.shared.open()
    }

    func logout() {
        Task {
            await DataStore.shared.finishWriting()
            if isLive { await Server.shared.logout() }
            clear()
            withAnimation(Motion.page) { state = .signedOut }
        }
    }

    private func sessionEnded() {
        guard state == .ready else { return }
        clear()
        withAnimation(Motion.page) { state = .signedOut }
        notice = nil
    }

    /// «Visualizza come» e ritorno: stessa finestra, dati dell'altro.
    func switchUser(to user: UserRecord?) {
        Task {
            await Self.reporting {
                let store = DataStore.shared
                await store.finishWriting()
                if let user { try await Server.shared.impersonate(user.id) } else { try await Server.shared.stopImpersonating() }
                store.reset()
                store.viewedUserID = user?.id
                await open()
            }
        }
    }

    /// Esegue un'azione e, se non riesce, lo dice in un avviso.
    static func reporting(_ work: () async throws -> Void) async {
        do { try await work() } catch is CancellationError {} catch ServerError.unauthorized {} catch { shared.notice = error.localizedDescription }
    }
}
