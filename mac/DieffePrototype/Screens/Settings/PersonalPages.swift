import SwiftUI

// MARK: - Profilo

struct AccountPage: View {
    let user: UserRecord
    /// Con «Visualizza come» la password degli altri non si tocca.
    let isViewing: Bool
    let say: (String) -> Void
    @State private var isChangingPassword = false

    var body: some View {
        SettingsForm {
            Section {
                HStack(spacing: 14) {
                    Text(user.name.split(separator: " ").prefix(2).compactMap(\.first).map(String.init).joined())
                        .font(.df(.body).weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                        .background(Color.accentColor.gradient, in: .circle)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(user.name).font(.df(.body).weight(.semibold))
                        Text(user.role.label).font(.df(.caption2)).foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 6)
                LabeledContent("Email") { Text(verbatim: user.email).textSelection(.enabled) }
            } footer: {
                SettingsNote("Nome, email e ruolo li cambia un amministratore, dalla pagina Utenti.")
            }
            Section {
                LabeledContent {
                    Button("Cambia password…") { isChangingPassword = true }.buttonStyle(.glass).disabled(isViewing)
                } label: {
                    Text("Password")
                    Text(isViewing ? "Stai guardando l'app come \(user.name): la password non si tocca." : "Verrai scollegato dagli altri dispositivi.").font(.df(.caption2))
                }
                if AppLock.isAvailable {
                    Toggle(isOn: Binding { AppLock.shared.isEnabled } set: { AppLock.shared.isEnabled = $0 }) {
                        Text("Blocca con Touch ID")
                        Text("All'apertura e dopo 5 minuti senza usare l'app. Vale anche la password del Mac.").font(.df(.caption2))
                    }
                }
            }
        }
        .sheet(isPresented: $isChangingPassword) { PasswordSheet { say("Password aggiornata. Le altre sessioni sono state disconnesse.") } }
    }
}

/// Le stesse regole di `ChangePasswordDialog.tsx`.
private struct PasswordSheet: View {
    @Environment(\.dismiss) private var dismiss
    let done: () -> Void
    @State private var current = ""
    @State private var new = ""
    @State private var confirm = ""
    @State private var tried = false
    @State private var work = SheetWork()

    private var currentError: String? { current.isEmpty ? "Inserisci la password attuale" : nil }
    private var newError: String? { PasswordRules.error(new) ?? (new == current ? "La nuova password deve essere diversa da quella attuale" : nil) }
    private var confirmError: String? { confirm == new ? nil : "Le password non coincidono" }

    var body: some View {
        SheetFrame(title: "Cambia password",
                   subtitle: "Per sicurezza, conferma la password attuale. Al salvataggio verrai disconnesso dagli altri dispositivi.",
                   work: work, action: "Aggiorna password", submit: save) {
            SecretField(title: "Password attuale", text: $current, error: tried ? currentError : nil, takesFocus: true)
            SecretField(title: "Nuova password", text: $new, prompt: "Minimo 8 caratteri", error: tried ? newError : nil)
            if !new.isEmpty { PasswordStrength(password: new).transition(.opacity) }
            SecretField(title: "Conferma la nuova password", text: $confirm, error: tried ? confirmError : nil)
        } extra: {}
        .frame(width: 440)
        .animation(Motion.smooth, value: new.isEmpty)
    }

    private func save() {
        tried = true
        guard currentError == nil, newError == nil, confirmError == nil else { return }
        work.run {
            try await DataStore.shared.changeMyPassword(from: current, to: new)
            dismiss()
            done()
        }
    }
}

private struct SecretField: View {
    let title: String
    @Binding var text: String
    var prompt = ""
    var error: String?
    var takesFocus = false
    @FocusState private var focused: Bool

    var body: some View {
        FieldGroup(title: title, error: error) {
            SecureField(title, text: $text, prompt: Text(prompt))
                .labelsHidden()
                .textFieldStyle(.plain)
                .font(.df(.body))
                .focused($focused)
                .padding(.horizontal, 12)
                .frame(height: 36)
                .modifier(FieldShape(isFocused: focused, hasError: error != nil))
        }
        .task {
            guard takesFocus else { return }
            try? await Task.sleep(for: .milliseconds(120))
            focused = true
        }
    }
}

/// Quattro tacche e una parola: «Debole»… «Forte».
struct PasswordStrength: View {
    let password: String

    var body: some View {
        let level = PasswordRules.strength(password)
        HStack(spacing: 4) {
            ForEach(1...4, id: \.self) { step in
                Capsule().fill(step <= level.score ? level.color : .primary.opacity(0.1)).frame(height: 4)
            }
            Text(level.label).font(.df(.footnote).weight(.medium)).foregroundStyle(.secondary).frame(width: 76, alignment: .trailing)
        }
        .animation(Motion.snappy, value: level.score)
        .accessibilityElement()
        .accessibilityLabel("Robustezza: \(level.label)")
    }
}

extension DataStore {
    /// Le altre mie sessioni si chiudono, come sul server.
    func changeMyPassword(from current: String, to new: String) async throws {
        if isLive { try await Server.shared.send("POST", "/api/auth/change-password", ["currentPassword": current, "newPassword": new]) }
        sessions.removeAll { $0.userID == Self.myUserID && $0.id != Self.mySessionID }
        audit.insert(AuditRecord(id: UUID().uuidString, date: .now, action: "user.password_changed", userID: Self.myUserID,
                                 subject: me.name, entityID: me.id, changes: []), at: 0)
    }
}

// MARK: - Notifiche

struct NotificationsPage: View {
    @AppStorage("notifications.desktop") private var isOn = true

    var body: some View {
        SettingsForm {
            Section {
                Toggle(isOn: $isOn) {
                    Text("Avvisi sul Mac")
                    Text("Compaiono in alto a destra anche quando l'app è dietro ad altre finestre.").font(.df(.caption2))
                }
            } footer: {
                SettingsNote("Firme dei clienti, assegnazioni e comunicazioni del team. Nella campanella le trovi comunque.")
            }
        }
    }
}

// MARK: - Aspetto

struct AppearancePage: View {
    @Bindable private var settings = AppearanceSettings.shared

    var body: some View {
        SettingsForm {
            Section {
                HStack(spacing: 18) {
                    ForEach(Appearance.allCases) { choice in
                        Button { settings.choice = choice } label: { AppearanceTile(choice: choice, isOn: settings.choice == choice) }
                            .buttonStyle(.plain)
                            .accessibilityLabel(choice.label)
                            .accessibilityAddTraits(settings.choice == choice ? .isSelected : [])
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
            } footer: {
                SettingsNote("«Automatico» segue il Mac. La stessa scelta è accanto alla campanella e nel menu Vista.")
            }
        }
    }
}

/// Una finestrina disegnata nell'aspetto che si sceglie.
private struct AppearanceTile: View {
    let choice: Appearance
    let isOn: Bool

    var body: some View {
        VStack(spacing: 9) {
            ZStack {
                switch choice {
                case .light: MiniWindow(isDark: false)
                case .dark: MiniWindow(isDark: true)
                case .system:
                    MiniWindow(isDark: false)
                    MiniWindow(isDark: true).mask { HStack(spacing: 0) { Color.clear; Color.black } }
                }
            }
            .frame(width: 128, height: 84)
            .clipShape(.rect(cornerRadius: 14))
            .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(Theme.hairline, lineWidth: 1) }
            .padding(4)
            .overlay { RoundedRectangle(cornerRadius: 18).strokeBorder(Color.accentColor, lineWidth: 2.5).opacity(isOn ? 1 : 0) }
            Text(choice.label).font(.df(.footnote).weight(isOn ? .semibold : .regular)).foregroundStyle(isOn ? .primary : .secondary)
        }
        .contentShape(.rect)
        .animation(Motion.snappy, value: isOn)
    }
}

private struct MiniWindow: View {
    let isDark: Bool

    var body: some View {
        let ink = isDark ? Color.white : .black
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 3) {
                    ForEach([0xFF5F57, 0xFEBC2E, 0x28C840] as [UInt32], id: \.self) { Circle().fill(Color(hex: $0)).frame(width: 5, height: 5) }
                }
                Capsule().fill(Color(hex: 0x3B82F6)).frame(width: 30, height: 6)
                Capsule().fill(ink.opacity(0.2)).frame(width: 26, height: 5)
                Capsule().fill(ink.opacity(0.2)).frame(width: 30, height: 5)
                Spacer(minLength: 0)
            }
            .padding(8)
            .background(ink.opacity(0.06))
            VStack(alignment: .leading, spacing: 7) {
                Capsule().fill(ink.opacity(0.55)).frame(width: 40, height: 7)
                RoundedRectangle(cornerRadius: 5).fill(isDark ? Color(white: 0.22) : .white).frame(height: 24)
                RoundedRectangle(cornerRadius: 5).fill(isDark ? Color(white: 0.22) : .white).frame(height: 24)
            }
            .padding(9)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .background(isDark ? Color(white: 0.12) : Color(white: 0.945))
    }
}

// MARK: - Assistenza alla scrittura

struct WritingPage: View {
    @Bindable private var prefs = WritingPrefs.shared

    var body: some View {
        SettingsForm {
            Section("Mentre scrivi una voce") {
                Toggle(isOn: $prefs.showsPriceMatches) {
                    Text("Voci simili dai preventivi passati")
                    Text("Sotto la descrizione compaiono le voci che le somigliano: si scelgono con un clic o con la freccia giù.").font(.df(.caption2))
                }
                Toggle(isOn: $prefs.suggestsPrices) {
                    Text("Suggerimenti di prezzo dell'assistente")
                    Text("Propone un prezzo quando smetti di scrivere.").font(.df(.caption2))
                }
                LabeledContent {
                    Button(prefs.isFree ? "Riattiva" : "Disattiva entrambi") { withAnimation(Motion.smooth) { prefs.isFree.toggle() } }.buttonStyle(.glass)
                } label: {
                    Text("Scrittura libera")
                    Text(prefs.isFree ? "Attiva: nessun suggerimento mentre scrivi." : "Spegne le voci simili e i suggerimenti in un colpo.").font(.df(.caption2))
                }
            }
            Section {
                Toggle("Titolo del preventivo", isOn: $prefs.correctsTitle)
                Toggle("Descrizioni delle voci", isOn: $prefs.correctsDescriptions)
                Toggle("Note", isOn: $prefs.correctsNotes)
                Picker("Attesa prima della correzione", selection: $prefs.delay) {
                    ForEach(WritingPrefs.delays, id: \.self) { Text($0 == 1 ? "1 secondo" : "\($0) secondi").tag($0) }
                }
                .disabled(!prefs.correctsTitle && !prefs.correctsDescriptions && !prefs.correctsNotes)
            } header: {
                Text("Correzione automatica")
            } footer: {
                SettingsNote("L'assistente sistema errori di battitura e maiuscole quando ti fermi, senza cambiare il senso. Queste scelte valgono solo su questo Mac.")
            }
        }
    }
}
