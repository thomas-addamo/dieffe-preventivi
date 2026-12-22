import SwiftUI

/// La pagina Utenti (PROGETTO.md §7.14), come oggi: chi può entrare, con che ruolo,
/// l'ultimo accesso, l'interruttore attivo e le azioni in fondo alla riga.
///
///     [Tutti 5] [Attivi 4] [Disattivati 1]                              (＋ Nuovo utente)
///     │ (DF) Davide Ferrero   ✎ Editor   Ultimo accesso    (●)  ⏱ 👁 ✎ 🗑 │
struct UsersScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private enum Filter: String, CaseIterable {
        case all = "Tutti", active = "Attivi", disabled = "Disattivati"
        func includes(_ user: UserRecord) -> Bool { self == .all || user.isDisabled == (self == .disabled) }
    }

    enum Sheet: Identifiable {
        case new, edit(UserRecord), accesses(UserRecord)
        var id: String {
            switch self {
            case .new: "nuovo"
            case .edit(let user): "modifica-\(user.id)"
            case .accesses(let user): "accessi-\(user.id)"
            }
        }
    }

    @State private var filter = Filter.all
    @State private var selected: String?
    @State private var sheet: Sheet?
    @State private var deleteRequest: UserRecord?
    @State private var message: String?
    @FocusState private var listFocused: Bool
    @Namespace private var glass

    private var smooth: Animation { Motion.resolve(Motion.smooth, reduceMotion: reduceMotion) }

    var body: some View {
        let found = model.store.users.filter { $0.matches(model.searchText) }
        let users = found.filter(filter.includes)
        let order = users.map(\.id)
        ScrollViewReader { proxy in
            ScrollView {
                Group {
                    if users.isEmpty { emptyState } else { rows(users) }
                }
                .padding(.horizontal, Theme.pageMargin)
                .padding(.top, 14)
                .padding(.bottom, 32)
                .animation(smooth, value: order)
                .pageEntrance()
            }
            .scrollEdgeEffectStyle(.soft, for: .top)
            .focusable()
            .focusEffectDisabled()
            .focused($listFocused)
            .modifier(SingleListKeyboard(selected: $selected, order: order, scroll: proxy, open: open) { id in
                if id != DataStore.myUserID { deleteRequest = model.store.user(id) }
            })
        }
        .safeAreaBar(edge: .top) {
            bar(found).padding(.horizontal, Theme.pageMargin).padding(.vertical, 10)
        }
        .onAppear { listFocused = true }
        .onChange(of: model.showNewUser, initial: true) { _, isAsked in
            guard isAsked else { return }
            model.showNewUser = false
            sheet = .new
        }
        .onChange(of: sheet == nil) { _, closed in if closed { listFocused = true } }
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .new: UserForm(original: nil) { saved($0, "\($0.firstName) può entrare con la password temporanea") }
            case .edit(let user): UserForm(original: user) { saved($0, "Utente aggiornato") }
            case .accesses(let user): AccessLogSheet(user: user)
            }
        }
        .modifier(DeleteUserAlert(request: $deleteRequest, disable: { setActive($0, false) }) { user in
            withAnimation(smooth) {
                model.store.deleteUser(user.id)
                message = "Utente eliminato"
            }
        })
        .toast($message)
    }

    private func bar(_ found: [UserRecord]) -> some View {
        HStack(spacing: 12) {
            GlassEffectContainer(spacing: 6) {
                HStack(spacing: 6) {
                    ForEach(Filter.allCases, id: \.self) { item in
                        GlassFilterChip(title: item.rawValue, count: found.filter(item.includes).count, isSelected: filter == item,
                                        id: item.rawValue, namespace: glass) {
                            withAnimation(Motion.resolve(Motion.glass, reduceMotion: reduceMotion)) { filter = item }
                        }
                    }
                }
            }
            .fixedSize()
            Spacer(minLength: 8)
            Button("Nuovo utente", systemImage: "plus") { sheet = .new }
                .buttonStyle(.glassProminent)
                .barControls()
                .fixedSize()
        }
    }

    // MARK: Elenco

    private func rows(_ users: [UserRecord]) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(users.enumerated()), id: \.element.id) { index, user in
                let next = index + 1 < users.count ? users[index + 1].id : nil
                RowShell(isSelected: selected == user.id) {
                    UserRow(user: user, isMe: user.id == DataStore.myUserID,
                            isActive: Binding { !user.isDisabled } set: { setActive(user, $0) },
                            accesses: { sheet = .accesses(user) }, view: { model.startViewing(as: user) },
                            edit: { open(user.id) }, delete: { deleteRequest = user })
                }
                .id(user.id)
                .onTapGesture { open(user.id) }
                .contextMenu { menu(user) }
                .accessibilityAction(named: "Modifica") { open(user.id) }
                .transition(.opacity)
                if let next {
                    Divider().padding(.leading, 57).padding(.trailing, 12)
                        .opacity(selected == user.id || selected == next ? 0 : 1)
                }
            }
        }
        .listCard()
    }

    @ViewBuilder
    private func menu(_ user: UserRecord) -> some View {
        Button("Modifica…", systemImage: "pencil") { open(user.id) }
        Button("Storico accessi", systemImage: "clock") { sheet = .accesses(user) }
        if user.canBeViewed { Button("Visualizza come \(user.firstName)", systemImage: "eye") { model.startViewing(as: user) } }
        Button("Copia email", systemImage: "doc.on.doc") { ClientLinks.copy(user.email) }
        if user.id != DataStore.myUserID {
            Divider()
            Button(user.isDisabled ? "Riattiva" : "Disattiva", systemImage: user.isDisabled ? "checkmark.circle" : "nosign") { setActive(user, user.isDisabled) }
            Button("Elimina…", systemImage: "trash", role: .destructive) { deleteRequest = user }
        }
    }

    private func open(_ id: String) {
        guard let user = model.store.user(id) else { return }
        withAnimation(Motion.snappy) { selected = id }
        sheet = .edit(user)
    }

    private func setActive(_ user: UserRecord, _ isActive: Bool) {
        var user = user
        user.isDisabled = !isActive
        withAnimation(smooth) {
            model.store.update(user)
            message = isActive ? "\(user.firstName) può di nuovo entrare" : "\(user.firstName) non può più entrare"
        }
    }

    /// Un utente nuovo si vede sempre: se un filtro o la ricerca lo nascondono, si tolgono.
    private func saved(_ user: UserRecord, _ text: String) {
        withAnimation(smooth) {
            if !filter.includes(user) { filter = .all }
            if !user.matches(model.searchText) { model.searchText = "" }
            selected = user.id
            message = text
        }
    }

    private var emptyState: some View {
        Group {
            if model.searchText.trimmingCharacters(in: .whitespaces).isEmpty {
                ContentUnavailableView("Nessun utente disattivato", systemImage: "person.crop.circle", description: Text("Tutti possono entrare."))
            } else {
                ContentUnavailableView.search(text: model.searchText)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 60)
    }
}

private extension UserRecord {
    /// Come sul server: mai se stessi, mai un altro amministratore, mai chi non può entrare.
    var canBeViewed: Bool { role != .admin && !isDisabled }
}

private struct UserRow: View {
    let user: UserRecord
    let isMe: Bool
    @Binding var isActive: Bool
    let accesses: () -> Void
    let view: () -> Void
    let edit: () -> Void
    let delete: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            HStack(spacing: 12) {
                UserAvatar(user: user)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 7) {
                        Text(user.name).font(.df(.body).weight(.semibold)).foregroundStyle(user.isDisabled ? .secondary : .primary)
                        if isMe { TagLabel(text: "Tu", color: Theme.accentInk) }
                        if user.isDisabled { TagLabel(text: "Disattivato", color: .secondary) }
                    }
                    Text(user.email).font(.df(.callout)).foregroundStyle(.secondary).truncationMode(.middle)
                }
                .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Label(user.role.label, systemImage: user.role.symbol)
                .labelStyle(RoleLabelStyle())
                .foregroundStyle(user.role.color)
                .frame(width: 156, alignment: .leading)
            RowColumn(title: "Ultimo accesso", value: user.lastLogin.map(Format.date) ?? "Mai")
                .frame(width: 104, alignment: .leading)
            Toggle("Può entrare", isOn: $isActive)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
                .opacity(isMe ? 0 : 1)
                .disabled(isMe)
                .accessibilityHidden(isMe)
                .help(isActive ? "Può entrare: spegni per disattivarlo" : "Non può entrare: accendi per riattivarlo")
            HStack(spacing: 2) {
                Button("Storico accessi", systemImage: "clock", action: accesses).help("Storico accessi")
                Button("Visualizza come", systemImage: "eye", action: view)
                    .help("Vedi l'app come la vede \(user.firstName)")
                    .hidden(!user.canBeViewed)
                Button("Modifica", systemImage: "pencil", action: edit).help("Modifica")
                Button("Elimina", systemImage: "trash", action: delete)
                    .buttonStyle(RowIconButtonStyle(tint: .red))
                    .help("Elimina")
                    .hidden(isMe)
            }
            .buttonStyle(RowIconButtonStyle())
        }
        .padding(.vertical, 8)
        .padding(.leading, 7)
        .padding(.trailing, 10)
        .contentShape(.rect)
        .accessibilityElement(children: .contain)
    }
}

private extension View {
    /// Tiene il posto: le icone delle righe restano in colonna.
    func hidden(_ isHidden: Bool) -> some View {
        opacity(isHidden ? 0 : 1).disabled(isHidden).accessibilityHidden(isHidden)
    }
}

private struct RoleLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 5) {
            configuration.icon.font(.system(size: 11, weight: .semibold))
            configuration.title.font(.df(.callout).weight(.medium))
        }
        .lineLimit(1)
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background(.primary.opacity(0.06), in: .capsule)
    }
}

/// Chi ha creato preventivi si può solo disattivare.
private struct DeleteUserAlert: ViewModifier {
    @Environment(AppModel.self) private var model
    @Binding var request: UserRecord?
    let disable: (UserRecord) -> Void
    let delete: (UserRecord) -> Void

    func body(content: Content) -> some View {
        let quotes = request.map(model.store.quoteCount) ?? 0
        content.alert(quotes == 0 ? "Eliminare \(request?.name ?? "")?" : "\(request?.name ?? "") non si può eliminare",
                      isPresented: Binding { request != nil } set: { if !$0 { request = nil } }, presenting: request) { user in
            if quotes == 0 {
                Button("Elimina", role: .destructive) { delete(user) }
            } else if !user.isDisabled {
                Button("Disattiva") { disable(user) }
            }
            Button(quotes > 0 && user.isDisabled ? "OK" : "Annulla", role: .cancel) {}
        } message: { user in
            Text(quotes == 0 ? "Non potrà più entrare. Questa azione non si può annullare."
                 : "Ha creato \(Format.count(quotes, "preventivo", "preventivi")), che resterebbero senza autore. "
                    + (user.isDisabled ? "È già disattivato: non può entrare." : "Puoi disattivarlo: non potrà più entrare e i preventivi restano."))
        }
    }
}
