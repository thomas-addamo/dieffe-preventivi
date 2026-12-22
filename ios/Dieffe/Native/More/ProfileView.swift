import SwiftUI
import UIKit

/// Aspetto dell'app: segue iOS oppure chiaro/scuro fissi.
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

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

/// Le pagine che si aprono dalle Impostazioni.
private enum SettingsRoute: Hashable { case company, help, app }

/// Impostazioni della tab bar, e Profilo nel foglio (come
/// src/app/(app)/profilo/ProfiloClient.tsx): identità, aspetto, sicurezza,
/// password, azienda, aiuto, esci.
struct ProfileView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @AppStorage("appearance") private var appearance: Appearance = .system
    var inSheet = false
    @State private var changingPassword = false
    @State private var confirmLogout = false

    var body: some View {
        @Bindable var lock = model.lock
        let user = model.currentUser

        List {
            Section {
                HStack(spacing: 16) {
                    InitialsAvatar(name: user?.name ?? "", size: 64)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(user?.name ?? "—")
                            .font(.df(.title3).weight(.semibold))
                        if let email = user?.email {
                            Text(email)
                                .font(.df(.subheadline))
                                .foregroundStyle(.secondary)
                        }
                        if let user {
                            Label(user.roleLabel, systemImage: "checkmark.shield.fill")
                                .font(.df(.caption).weight(.semibold))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .foregroundStyle(Color.accentColor)
                                .background(Color.accentColor.opacity(0.12), in: Capsule())
                        }
                    }
                }
                .padding(.vertical, 6)
            }

            Section("Aspetto") {
                Picker("Tema", selection: $appearance) {
                    ForEach(Appearance.allCases) { Label($0.label, systemImage: $0.symbol).tag($0) }
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }

            Section {
                Toggle(isOn: $lock.isEnabled) {
                    Label("Blocca con \(AppLock.biometryName)", systemImage: "faceid")
                }
                .disabled(!AppLock.biometryAvailable)
                Button {
                    changingPassword = true
                } label: {
                    Label("Cambia password", systemImage: "key")
                }
            } header: { SwiftUI.Group {
                Text("Sicurezza")
            }.font(.df(.headline)) } footer: { SwiftUI.Group {
                Text("\(AppLock.biometryName) all'apertura e quando torni all'app dopo più di un minuto.")
            }.font(.df(.footnote)) }

            NotificationsSection()

            if model.canEdit { AutoCorrectSettingsSection() }

            if user?.role == "admin" {
                Section("Azienda") {
                    NavigationLink(value: SettingsRoute.company) {
                        Label("Impostazioni azienda", systemImage: "building.2")
                    }
                }
            }

            Section("App") {
                NavigationLink(value: SettingsRoute.help) {
                    Label("Aiuto", systemImage: "questionmark.circle")
                }
                NavigationLink(value: SettingsRoute.app) {
                    Label("App iPhone", systemImage: "iphone")
                }
                LabeledContent("Versione", value: "\(AppConfig.version) (\(AppConfig.build))")
            }

            Section {
                Button(role: .destructive) {
                    confirmLogout = true
                } label: {
                    Label("Esci", systemImage: "rectangle.portrait.and.arrow.right")
                        .foregroundStyle(.red)
                }
            }
        }
        .navigationDestination(for: SettingsRoute.self) { route in
            switch route {
            case .company: CompanySettingsView()
            case .help: HelpView()
            case .app: SettingsView(embedded: true)
            }
        }
        .dieffeTitle(inSheet ? "Profilo" : "Impostazioni")
        .navigationBarTitleDisplayMode(inSheet ? .inline : .large)
        .toolbar {
            if inSheet {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fine", systemImage: "checkmark") { dismiss() }
                }
            }
        }
        .sheet(isPresented: $changingPassword) {
            ChangePasswordView()
        }
        .confirmationDialog("Vuoi uscire?", isPresented: $confirmLogout, titleVisibility: .visible) {
            Button("Esci", role: .destructive) {
                dismiss()
                Task { await model.logout() }
            }
        } message: {
            Text("Per rientrare servono email e password.")
        }
    }
}

/// Cambio password (POST /api/auth/change-password), con le regole del sito:
/// almeno 8 caratteri, una lettera e un numero.
struct ChangePasswordView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var current = ""
    @State private var new = ""
    @State private var repeatNew = ""
    @State private var saving = false
    @State private var error: String?
    @State private var done = false

    private var rules: [(String, Bool)] {
        [("Almeno 8 caratteri", new.count >= 8),
         ("Almeno una lettera", new.contains { $0.isLetter }),
         ("Almeno un numero", new.contains { $0.isNumber }),
         ("Le due password coincidono", !new.isEmpty && new == repeatNew)]
    }

    private var valid: Bool { !current.isEmpty && rules.allSatisfy(\.1) && new != current }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    SecureField("Password attuale", text: $current)
                        .textContentType(.password)
                }
                Section {
                    SecureField("Nuova password", text: $new)
                        .textContentType(.newPassword)
                    SecureField("Ripeti la nuova password", text: $repeatNew)
                        .textContentType(.newPassword)
                } footer: { SwiftUI.Group {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(rules, id: \.0) { rule in
                            Label(rule.0, systemImage: rule.1 ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(rule.1 ? .green : .secondary)
                        }
                    }
                    .padding(.top, 4)
                }.font(.df(.footnote)) }
                if let error {
                    Section { Label(error, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.red) }
                }
            }
            .dieffeInlineTitle("Cambia password")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annulla", systemImage: "xmark") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if saving {
                        ProgressView()
                    } else {
                        Button("Salva", systemImage: "checkmark") { save() }.disabled(!valid)
                    }
                }
            }
            .alert("Password aggiornata", isPresented: $done) {
                Button("OK") { dismiss() }
            }
        }
    }

    private func save() {
        saving = true
        error = nil
        Task {
            defer { saving = false }
            do {
                try await APIClient.shared.send("POST", "/api/auth/change-password",
                                                json: ["currentPassword": current, "newPassword": new],
                                                as: Empty.self, sessionOn401: false)
                done = true
            } catch {
                self.error = error.localizedDescription
            }
        }
    }
}

/// Notifiche di sistema per questo iPhone (vedi LocalNotifier).
private struct NotificationsSection: View {
    @Environment(\.openURL) private var openURL
    private var notifier: LocalNotifier { .shared }
    @State private var working = false

    var body: some View {
        Section {
            Toggle(isOn: Binding(
                get: { notifier.isEnabled },
                set: { on in
                    if on {
                        working = true
                        Task { _ = await notifier.enable(); working = false }
                    } else {
                        notifier.disable()
                    }
                }
            )) {
                Label("Notifiche su questo iPhone", systemImage: "bell.badge")
            }
            .disabled(working || notifier.authorization == .denied)
            if notifier.authorization == .denied || (notifier.isEnabled && !notifier.alertsAllowed) {
                Button("Consenti le notifiche in Impostazioni", systemImage: "gear") {
                    if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                }
            }
            if notifier.isEnabled, let last = notifier.lastCheck {
                LabeledContent("Ultimo controllo", value: last.formatted(date: .omitted, time: .shortened))
            }
        } header: { SwiftUI.Group {
            Text("Notifiche")
        }.font(.df(.headline)) } footer: { SwiftUI.Group {
            Text((notifier.isEnabled && !notifier.alertsAllowed
                  ? "iOS mostra solo il numero sull'icona: in Impostazioni › Notifiche › Dieffe attiva gli avvisi. "
                  : "") + "Con l'app aperta arrivano subito. In background è iOS a decidere quando controllare: a volte dopo pochi minuti, a volte dopo ore. Se chiudi l'app dal selettore app, iOS non la risveglia più e le notifiche arrivano solo quando la riapri.")
        }.font(.df(.footnote)) }
    }
}
