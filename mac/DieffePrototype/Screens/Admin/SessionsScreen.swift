import SwiftUI

/// La pagina Sessioni attive (PROGETTO.md §7.14), come oggi: chi è collegato, da
/// dove, fino a quando, e «Termina» per farlo uscire da quel dispositivo.
struct SessionsScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selected: String?
    @State private var message: String?
    @State private var width: CGFloat = 0
    @FocusState private var listFocused: Bool

    private var smooth: Animation { Motion.resolve(Motion.smooth, reduceMotion: reduceMotion) }

    var body: some View {
        let search = model.searchText.trimmingCharacters(in: .whitespaces)
        let sessions = model.store.sessions.filter { session in
            search.isEmpty || session.ip.contains(search) || session.device.rawValue.localizedStandardContains(search)
                || model.store.user(session.userID)?.matches(search) == true
        }.sorted { $0.createdAt > $1.createdAt }
        let order = sessions.map(\.id)
        ScrollViewReader { proxy in
            ScrollView {
                Group {
                    if sessions.isEmpty {
                        ContentUnavailableView.search(text: search).frame(maxWidth: .infinity).padding(.top, 60)
                    } else {
                        rows(sessions)
                    }
                }
                .padding(.horizontal, Theme.pageMargin)
                .padding(.top, 10)
                .padding(.bottom, 32)
                .animation(smooth, value: order)
                .pageEntrance()
            }
            // Misurata fuori dallo scorrimento: dentro, una riga troppo larga misurerebbe se stessa.
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            .scrollEdgeEffectStyle(.soft, for: .top)
            .focusable()
            .focusEffectDisabled()
            .focused($listFocused)
            .modifier(SingleListKeyboard(selected: $selected, order: order, scroll: proxy, delete: end))
        }
        .safeAreaBar(edge: .top) {
            Label("«Termina» fa uscire la persona da quel dispositivo: per rientrare dovrà rimettere la password.", systemImage: "info.circle")
                .font(.df(.callout))
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Theme.pageMargin)
                .padding(.vertical, 10)
        }
        .onAppear { listFocused = true }
        .toast($message)
    }

    private func rows(_ sessions: [SessionRecord]) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(sessions.enumerated()), id: \.element.id) { index, session in
                let next = index + 1 < sessions.count ? sessions[index + 1].id : nil
                RowShell(isSelected: selected == session.id) {
                    SessionRow(session: session, user: model.store.user(session.userID), compact: width < 980) { end(session.id) }
                }
                .id(session.id)
                .onTapGesture {
                    listFocused = true
                    withAnimation(Motion.snappy) { selected = session.id }
                }
                .contextMenu {
                    Button("Copia indirizzo IP", systemImage: "doc.on.doc") { ClientLinks.copy(session.ip) }
                    if session.id != DataStore.mySessionID {
                        Divider()
                        Button("Termina", systemImage: "rectangle.portrait.and.arrow.right", role: .destructive) { end(session.id) }
                    }
                }
                .transition(.opacity)
                if let next {
                    Divider().padding(.leading, 57).padding(.trailing, 12)
                        .opacity(selected == session.id || selected == next ? 0 : 1)
                }
            }
        }
        .listCard()
    }

    /// Mai la propria: per uscire c'è «Esci».
    private func end(_ id: String) {
        guard id != DataStore.mySessionID, model.store.allowsWriting() else { return }
        withAnimation(smooth) {
            model.store.endSession(id)
            message = "Sessione terminata"
        }
    }
}

private struct SessionRow: View {
    let session: SessionRecord
    let user: UserRecord?
    let compact: Bool
    let end: () -> Void

    private var expiry: String { session.isImpersonated ? Format.moment(session.expiresAt) : Format.date(session.expiresAt) }
    private var isCurrent: Bool { session.id == DataStore.mySessionID }

    var body: some View {
        HStack(spacing: 14) {
            HStack(spacing: 12) {
                UserAvatar(user: user)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 7) {
                        Text(user?.name ?? "Utente eliminato").font(.df(.body).weight(.semibold))
                        if isCurrent { TagLabel(text: "Sessione corrente", color: Theme.accentInk) }
                        if session.isImpersonated { TagLabel(text: "Visualizza come", color: Theme.extraInk) }
                    }
                    Text(user?.email ?? "").font(.df(.callout)).foregroundStyle(.secondary).truncationMode(.middle)
                }
                .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            RowColumn(title: "Dispositivo", value: session.device.rawValue, symbol: session.device.symbol).frame(width: 140, alignment: .leading)
            if !compact {
                RowColumn(title: "Indirizzo IP", value: session.ip, isMono: true).frame(width: 112, alignment: .leading)
            }
            RowColumn(title: "Entrato il", value: Format.moment(session.createdAt)).frame(width: 148, alignment: .leading)
            if !compact {
                RowColumn(title: "Scade il", value: expiry).frame(width: 148, alignment: .leading)
            }
            Button("Termina", role: .destructive, action: end)
                .buttonStyle(.glass)
                .foregroundStyle(.red)
                .barControls()
                .fixedSize()
                .opacity(isCurrent ? 0 : 1)
                .disabled(isCurrent)
                .accessibilityHidden(isCurrent)
                .help("Fai uscire \(user?.firstName ?? "l'utente") da questo dispositivo")
        }
        .padding(.vertical, 8)
        .padding(.leading, 7)
        .padding(.trailing, 10)
        .contentShape(.rect)
        .help(compact ? "IP \(session.ip) · scade il \(expiry)" : "")
        .accessibilityElement(children: .contain)
    }
}
