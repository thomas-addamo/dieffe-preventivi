import SwiftUI

/// Accesso (PROGETTO.md §7.1): niente barra laterale, colori Dieffe sfumati in movimento
/// lento e una scheda di vetro. Copre anche l'attesa dei dati e quando il server non risponde.
struct LoginScreen: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let account = Account.shared

    var body: some View {
        ZStack {
            LoginBackground().ignoresSafeArea()
            Group {
                switch account.state {
                case .loading, .ready: LoadingMark()
                case .signedOut: LoginCard(source: account.source)
                case .newPassword: FirstPasswordCard()
                case .failed(let reason): FailedCard(reason: reason)
                }
            }
            .transition(reduceMotion ? AnyTransition.opacity : AnyTransition.opacity.combined(with: .scale(scale: 0.97)))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(alignment: .bottom) {
            HStack(spacing: 14) {
                if DataSource.canChoose, account.state != .loading { SourcePicker() }
                Text("Versione \(AppInfo.version)").font(.df(.footnote)).foregroundStyle(.secondary)
            }
            .padding(.bottom, 22)
        }
        .navigationTitle("Dieffe")
        .toolbar(removing: .title)
        .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
    }
}

/// Un giro ogni 20 secondi: si nota appena.
private struct LoginBackground: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { context in
            let angle = reduceMotion ? 0.6 : context.date.timeIntervalSinceReferenceDate / 20 * 2 * .pi
            MeshGradient(width: 3, height: 3, points: Self.points(angle), colors: colors)
        }
    }

    private static func points(_ angle: Double) -> [SIMD2<Float>] {
        func wave(_ shift: Double, _ size: Double) -> Float { Float(sin(angle + shift) * size) }
        return [[0, 0], [0.5 + wave(0, 0.14), 0], [1, 0],
                [0, 0.5 + wave(1.4, 0.16)], [0.5 + wave(2.6, 0.2), 0.5 + wave(4.1, 0.18)], [1, 0.5 + wave(3.3, 0.16)],
                [0, 1], [0.5 + wave(5.2, 0.14), 1], [1, 1]]
    }

    private var colors: [Color] {
        let base = Theme.pageFill
        let strength = colorScheme == .dark ? 0.42 : 0.26
        func tint(_ hex: UInt32, _ part: Double) -> Color { base.mix(with: Color(hex: hex), by: strength * part) }
        return [tint(0x1E40AF, 0.7), tint(0x2563EB, 0.9), tint(0x7C3AED, 0.55),
                tint(0x3B82F6, 0.6), tint(0x1E40AF, 1), tint(0x2563EB, 0.65),
                base, tint(0x7C3AED, 0.45), tint(0x1E40AF, 0.6)]
    }
}

private struct LoginMark: View {
    var size: CGFloat = 64

    var body: some View {
        Image("Logo").resizable().scaledToFit().frame(width: size, height: size)
            .shadow(color: .black.opacity(0.14), radius: 12, y: 6)
            .accessibilityHidden(true)
    }
}

/// Mentre arrivano i dati: il logo respira piano.
private struct LoadingMark: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isSlow = false

    var body: some View {
        VStack(spacing: 22) {
            LoginMark(size: 72)
                .phaseAnimator([1.0, 1.05]) { view, scale in view.scaleEffect(reduceMotion ? 1 : scale) } animation: { _ in .easeInOut(duration: 1.1) }
            Text("Carico i tuoi dati…").font(.df(.callout)).foregroundStyle(.secondary).opacity(isSlow ? 1 : 0)
        }
        .task {
            // Se è veloce non serve dirlo.
            try? await Task.sleep(for: .seconds(1))
            withAnimation(Motion.smooth) { isSlow = true }
        }
        .accessibilityElement()
        .accessibilityLabel("Carico i tuoi dati")
    }
}

/// La scheda di vetro al centro; con un errore fa «no».
private struct LoginPanel<Content: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let title: String
    let subtitle: String
    var refusals = 0
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 22) {
            VStack(spacing: 14) {
                LoginMark()
                VStack(spacing: 4) {
                    Text(title).font(.dfSerif(size: 28)).accessibilityAddTraits(.isHeader)
                    Text(subtitle).font(.df(.callout)).foregroundStyle(.secondary).multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            content
        }
        .padding(32)
        .frame(width: 400)
        .glassEffect(.regular, in: .rect(cornerRadius: 30))
        .keyframeAnimator(initialValue: 0.0, trigger: reduceMotion ? 0 : refusals) { view, x in
            view.offset(x: x)
        } keyframes: { _ in
            KeyframeTrack {
                CubicKeyframe(-12, duration: 0.07)
                CubicKeyframe(10, duration: 0.09)
                CubicKeyframe(-7, duration: 0.09)
                CubicKeyframe(4, duration: 0.08)
                CubicKeyframe(0, duration: 0.08)
            }
        }
        .buttonBorderShape(.capsule)
        .padding(.bottom, 40)
    }
}

private struct LoginCard: View {
    let source: DataSource
    private let account = Account.shared
    @State private var email = ""
    @State private var password = ""
    @State private var isWorking = false
    @State private var problem: String?
    @State private var refusals = 0
    @FocusState private var focus: Field?

    private enum Field { case email, password }

    var body: some View {
        LoginPanel(title: "Bentornato", subtitle: source == .demo ? "Guarda l'app con dati inventati, senza accesso." : "Accedi a Dieffe Preventivi", refusals: refusals) {
            if source == .demo {
                BigButton(title: "Apri la dimostrazione") { account.choose(.demo) }
            } else {
                VStack(spacing: 10) {
                    LoginField(symbol: "envelope", isFocused: focus == .email, hasError: problem != nil) {
                        TextField("Email", text: $email).textContentType(.username).focused($focus, equals: .email).onSubmit { focus = .password }
                    }
                    LoginField(symbol: "lock", isFocused: focus == .password, hasError: problem != nil) {
                        SecureField("Password", text: $password).textContentType(.password).focused($focus, equals: .password).onSubmit(login)
                    }
                    if let problem { ProblemText(text: problem) }
                }
                BigButton(title: "Accedi", isWorking: isWorking, action: login)
                    .disabled(email.trimmed == nil || password.isEmpty || isWorking)
            }
        }
        .onChange(of: email + password) { if problem != nil { withAnimation(Motion.snappy) { problem = nil } } }
        .task(id: source) {
            try? await Task.sleep(for: .milliseconds(150))
            focus = email.isEmpty ? .email : .password
        }
    }

    private func login() {
        guard let name = email.trimmed, !password.isEmpty, !isWorking else { return }
        isWorking = true
        Task {
            do { try await account.login(email: name.lowercased(), password: password) } catch {
                withAnimation(Motion.snappy) { problem = error.localizedDescription }
                refusals += 1
                focus = .password
            }
            isWorking = false
        }
    }
}

/// Primo accesso, o password reimpostata da un amministratore.
private struct FirstPasswordCard: View {
    @State private var password = ""
    @State private var again = ""
    @State private var isWorking = false
    @State private var problem: String?
    @State private var refusals = 0
    @FocusState private var focus: Int?

    var body: some View {
        LoginPanel(title: "Scegli la password", subtitle: "Quella con cui sei entrato era provvisoria: scrivine una tua.", refusals: refusals) {
            VStack(spacing: 10) {
                LoginField(symbol: "lock", isFocused: focus == 0, hasError: problem != nil) {
                    SecureField("Nuova password", text: $password).textContentType(.newPassword).focused($focus, equals: 0).onSubmit { focus = 1 }
                }
                if !password.isEmpty { PasswordStrength(password: password).transition(.opacity) }
                LoginField(symbol: "lock.rotation", isFocused: focus == 1, hasError: problem != nil) {
                    SecureField("Ripeti la password", text: $again).textContentType(.newPassword).focused($focus, equals: 1).onSubmit(save)
                }
                if let problem { ProblemText(text: problem) }
            }
            .animation(Motion.smooth, value: password.isEmpty)
            BigButton(title: "Salva ed entra", isWorking: isWorking, action: save).disabled(password.isEmpty || again.isEmpty || isWorking)
        }
        .onChange(of: password + again) { problem = nil }
        .task { focus = 0 }
    }

    private func save() {
        guard !isWorking else { return }
        if let error = PasswordRules.error(password) ?? (password == again ? nil : "Le password non coincidono") { return refuse(error) }
        isWorking = true
        Task {
            do { try await Account.shared.setFirstPassword(password) } catch { refuse(error.localizedDescription) }
            isWorking = false
        }
    }

    private func refuse(_ text: String) {
        withAnimation(Motion.snappy) { problem = text }
        refusals += 1
    }
}

private struct FailedCard: View {
    let reason: String

    var body: some View {
        LoginPanel(title: "Non riesco ad aprire i dati", subtitle: reason) {
            VStack(spacing: 10) {
                BigButton(title: "Riprova") { Account.shared.retry() }.keyboardShortcut(.defaultAction)
                Button("Esci dall'account") { Account.shared.logout() }.buttonStyle(.link).font(.df(.callout))
            }
        }
    }
}

// MARK: - Pezzi

private struct LoginField<Content: View>: View {
    let symbol: String
    let isFocused: Bool
    let hasError: Bool
    @ViewBuilder let content: Content

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: symbol).font(.system(size: 14, weight: .medium)).foregroundStyle(.secondary).frame(width: 20)
            content.textFieldStyle(.plain).font(.df(.body))
        }
        .padding(.horizontal, 14)
        .frame(height: 44)
        .modifier(FieldShape(isFocused: isFocused, hasError: hasError))
    }
}

private struct ProblemText: View {
    let text: String

    var body: some View {
        Label(text, systemImage: "exclamationmark.circle.fill")
            .font(.df(.footnote))
            .foregroundStyle(.red)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 4)
            .transition(.opacity)
    }
}

private struct BigButton: View {
    let title: String
    var isWorking = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Text(title).opacity(isWorking ? 0 : 1)
                if isWorking { ProgressView().controlSize(.small) }
            }
            .font(.df(.body).weight(.semibold))
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.glassProminent)
        .controlSize(.extraLarge)
    }
}

/// Solo nelle versioni di prova: da dove arrivano i dati.
private struct SourcePicker: View {
    @State private var isOpen = false
    private let account = Account.shared

    var body: some View {
        Button { isOpen = true } label: {
            Label(account.source.label, systemImage: account.source.symbol).font(.df(.footnote).weight(.medium))
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.capsule)
        .help("Scegli i dati con cui provare l'app")
        .roundPopover(isPresented: $isOpen) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Con quali dati?").font(.df(.headline)).padding(.horizontal, 10).padding(.bottom, 4)
                ForEach(DataSource.allCases) { source in
                    SourceRow(source: source, isOn: source == account.source) {
                        isOpen = false
                        withAnimation(Motion.smooth) { account.choose(source) }
                    }
                }
            }
            .padding(12)
            .frame(width: 340)
        }
    }
}

private struct SourceRow: View {
    let source: DataSource
    let isOn: Bool
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: source.symbol).font(.system(size: 16, weight: .medium)).foregroundStyle(Color.accentColor).frame(width: 24)
                VStack(alignment: .leading, spacing: 2) {
                    Text(source.label).font(.df(.callout).weight(.medium))
                    Text(source.detail).font(.df(.footnote)).foregroundStyle(.secondary).multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                if isOn { Image(systemName: "checkmark").foregroundStyle(Color.accentColor) }
            }
            .padding(10)
            .background(.primary.opacity(hovering ? 0.07 : 0), in: .rect(cornerRadius: 11))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}
