import SwiftUI

/// Nuovo utente o modifica, con i campi di oggi.
struct UserForm: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let original: UserRecord?
    let done: (UserRecord) -> Void
    @State private var name: String
    @State private var email: String
    @State private var role: UserRole
    @State private var password = ""
    @State private var showsPassword = false
    @State private var hasCopied = false
    @State private var tried = false
    @FocusState private var passwordFocused: Bool

    init(original: UserRecord?, done: @escaping (UserRecord) -> Void) {
        self.original = original
        self.done = done
        _name = State(initialValue: original?.name ?? "")
        _email = State(initialValue: original?.email ?? "")
        _role = State(initialValue: original?.role ?? .editor)
    }

    private var isMe: Bool { original?.id == DataStore.myUserID }
    private var cleanName: String { name.trimmingCharacters(in: .whitespaces) }
    private var cleanEmail: String { email.trimmingCharacters(in: .whitespaces).lowercased() }
    private var nameError: String? { cleanName.count < 2 ? "Scrivi il nome" : nil }
    private var emailError: String? {
        guard original == nil else { return nil }
        if cleanEmail.wholeMatch(of: /[^@\s]+@[^@\s]+\.[^@\s]{2,}/) == nil { return "Scrivi un'email valida" }
        return model.store.isEmailTaken(cleanEmail) ? "C'è già un utente con questa email" : nil
    }
    private var passwordError: String? { original != nil && password.isEmpty ? nil : PasswordRules.error(password) }

    var body: some View {
        SheetFrame(title: original == nil ? "Nuovo utente" : "Modifica utente", subtitle: original?.email,
                   action: original == nil ? "Crea" : "Salva", submit: save) {
            SheetField(title: "Nome", text: $name, prompt: "Mario Rossi", error: tried ? nameError : nil, takesFocus: original == nil)
            if original == nil {
                SheetField(title: "Email", text: $email, prompt: "nome@esempio.it", error: tried ? emailError : nil)
            }
            passwordField
            rolePicker
        } extra: {}
        .frame(width: 480)
    }

    private var passwordField: some View {
        FieldGroup(title: original == nil ? "Password temporanea" : "Reimposta password", error: tried ? passwordError : nil) {
            HStack(spacing: 4) {
                Group {
                    if showsPassword {
                        TextField("Password", text: $password, prompt: Text(prompt)).font(.system(size: 14, design: .monospaced))
                    } else {
                        SecureField("Password", text: $password, prompt: Text(prompt)).font(.df(.body))
                    }
                }
                .labelsHidden()
                .textFieldStyle(.plain)
                .focused($passwordFocused)
                if !password.isEmpty {
                    Button("Copia", systemImage: hasCopied ? "checkmark" : "doc.on.doc", action: copy)
                        .buttonStyle(RowIconButtonStyle(tint: hasCopied ? .green : .secondary))
                        .contentTransition(.symbolEffect(.replace))
                        .help("Copia la password")
                    Button(showsPassword ? "Nascondi" : "Mostra", systemImage: showsPassword ? "eye.slash" : "eye") { showsPassword.toggle() }
                        .buttonStyle(RowIconButtonStyle())
                        .help(showsPassword ? "Nascondi" : "Mostra")
                }
            }
            .padding(.leading, 12)
            .padding(.trailing, 6)
            .frame(height: 36)
            .modifier(FieldShape(isFocused: passwordFocused, hasError: tried && passwordError != nil))
            if !password.isEmpty { strength.transition(.opacity) }
            if original == nil || !password.isEmpty {
                Label(original == nil ? "Dovrà cambiarla al primo accesso." : isMe ? "Dovrai cambiarla al prossimo accesso."
                        : "Verrà scollegato da tutti i dispositivi e dovrà cambiarla al prossimo accesso.", systemImage: "info.circle")
                    .font(.df(.footnote))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .overlay(alignment: .topTrailing) {
            Button("Genera sicura", systemImage: "wand.and.stars") {
                withAnimation(Motion.smooth) {
                    password = PasswordRules.generate()
                    showsPassword = true
                }
                copy()
            }
            .buttonStyle(.link)
            .font(.df(.footnote).weight(.medium))
            .help("Crea una password sicura e la copia negli appunti")
        }
        .animation(Motion.smooth, value: password.isEmpty)
        .onChange(of: password) { hasCopied = false }
    }

    private var prompt: String { original == nil ? "Minimo 8 caratteri" : "Lascia vuoto per non cambiarla" }

    private var strength: some View {
        let level = PasswordRules.strength(password)
        return HStack(spacing: 4) {
            ForEach(1...4, id: \.self) { step in
                Capsule().fill(step <= level.score ? level.color : .primary.opacity(0.1)).frame(height: 4)
            }
            Text(level.label).font(.df(.footnote).weight(.medium)).foregroundStyle(.secondary).frame(width: 76, alignment: .trailing)
        }
        .animation(Motion.snappy, value: level.score)
        .accessibilityElement()
        .accessibilityLabel("Robustezza: \(level.label)")
    }

    private var rolePicker: some View {
        FieldGroup(title: "Ruolo") {
            VStack(spacing: 2) {
                ForEach(UserRole.allCases) { item in
                    Button { withAnimation(Motion.snappy) { role = item } } label: {
                        HStack(spacing: 12) {
                            Image(systemName: role == item ? "largecircle.fill.circle" : "circle")
                                .font(.system(size: 15))
                                .foregroundStyle(role == item ? Color.accentColor : .secondary)
                                .contentTransition(.symbolEffect(.replace))
                            VStack(alignment: .leading, spacing: 1) {
                                Text(item.label).font(.df(.callout).weight(.medium))
                                Text(item.detail).font(.df(.footnote)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(role == item ? Color.accentColor.opacity(0.12) : .clear, in: .rect(cornerRadius: 9))
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(role == item ? .isSelected : [])
                }
            }
            .padding(3)
            .background(.primary.opacity(0.04), in: .rect(cornerRadius: 12))
            .opacity(isMe ? 0.5 : 1)
            .disabled(isMe)
            if isMe {
                Text("Non puoi toglierti da solo il ruolo di amministratore.").font(.df(.footnote)).foregroundStyle(.secondary)
            }
        }
    }

    private func copy() {
        ClientLinks.copy(password)
        // Dopo `onChange`, che azzera la spunta quando la password cambia.
        Task { withAnimation(Motion.snappy) { hasCopied = true } }
    }

    private func save() {
        tried = true
        guard nameError == nil, emailError == nil, passwordError == nil else { return }
        var user = original ?? UserRecord(id: UUID().uuidString, name: "", email: cleanEmail, role: role)
        user.name = cleanName
        user.role = role
        withAnimation(Motion.smooth) {
            if original == nil { model.store.users.insert(user, at: 0) } else { model.store.update(user, resetsPassword: !password.isEmpty) }
        }
        dismiss()
        done(user)
    }
}

/// Gli ultimi accessi di un utente.
struct AccessLogSheet: View {
    @Environment(\.dismiss) private var dismiss
    let user: UserRecord
    private let entries: [AccessEntry]

    init(user: UserRecord) {
        self.user = user
        entries = SampleAdmin.accesses(of: user)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Storico accessi").font(.dfSerif(size: 24)).accessibilityAddTraits(.isHeader)
                Text(user.name + (user.lastLogin.map { " · ultima connessione \(Format.daysAgo($0))" } ?? ""))
                    .font(.df(.callout)).foregroundStyle(.secondary)
            }
            if entries.isEmpty {
                ContentUnavailableView("Nessun accesso registrato", systemImage: "clock").frame(height: 180)
            } else {
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(entries) { entry in
                            HStack(spacing: 12) {
                                Image(systemName: entry.succeeded ? "checkmark.circle.fill" : "xmark.circle.fill")
                                    .font(.system(size: 16))
                                    .foregroundStyle(entry.succeeded ? .green : .red)
                                    .accessibilityHidden(true)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(entry.succeeded ? "Entrato" : "Accesso non riuscito").font(.df(.callout).weight(.semibold))
                                    Text(Format.moment(entry.date)).font(.df(.callout)).monospacedDigit().foregroundStyle(.secondary)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                HStack(spacing: 6) {
                                    Image(systemName: entry.device.symbol).frame(width: 20)
                                    Text(entry.device.rawValue)
                                }
                                .font(.df(.callout)).foregroundStyle(.secondary).frame(width: 140, alignment: .leading)
                                Text(entry.ip).font(.system(size: 12.5, design: .monospaced)).foregroundStyle(.secondary)
                                    .frame(width: 112, alignment: .trailing)
                            }
                            .padding(.vertical, 8)
                            .accessibilityElement(children: .combine)
                            if entry.id != entries.last?.id { Divider().padding(.leading, 28) }
                        }
                    }
                }
                .scrollBounceBehavior(.basedOnSize)
                .frame(maxHeight: 420)
                .fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                Spacer()
                Button("Chiudi") { dismiss() }.buttonStyle(.glassProminent).keyboardShortcut(.defaultAction)
            }
            .controlSize(.large)
        }
        .padding(24)
        .frame(width: 560)
        .buttonBorderShape(.capsule)
        .onExitCommand { dismiss() }
    }
}
