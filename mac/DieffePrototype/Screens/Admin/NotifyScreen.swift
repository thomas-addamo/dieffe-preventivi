import SwiftUI

/// La pagina Invia notifica (PROGETTO.md §7.14), come oggi: a sinistra si scrive,
/// a destra si vede già la notifica com'è. Se è anche per te, appena inviata
/// compare davvero in alto a destra.
struct NotifyScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var tried = false
    @State private var message: String?

    private var smooth: Animation { Motion.resolve(Motion.smooth, reduceMotion: reduceMotion) }

    var body: some View {
        @Bindable var model = model
        ScrollView {
            HStack(alignment: .top, spacing: 32) {
                form($model.notice).frame(maxWidth: 640)
                preview.frame(width: 320)
            }
            .padding(.horizontal, Theme.pageMargin)
            .padding(.top, 18)
            .padding(.bottom, 32)
            .frame(maxWidth: .infinity)
            .pageEntrance()
        }
        .scrollEdgeEffectStyle(.soft, for: .top)
        .toast($message)
    }

    // MARK: Modulo

    private func form(_ draft: Binding<NoticeDraft>) -> some View {
        let notice = draft.wrappedValue
        return VStack(alignment: .leading, spacing: 20) {
            FieldGroup(title: "Tipo") {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible())], spacing: 8) {
                    ForEach(NoticeKind.sendable, id: \.self) { kind in
                        KindCard(kind: kind, isSelected: notice.kind == kind) {
                            withAnimation(Motion.resolve(Motion.snappy, reduceMotion: reduceMotion)) { draft.wrappedValue.kind = kind }
                        }
                    }
                }
            }
            SheetField(title: "Titolo", text: limited(draft.title, NoticeDraft.titleLimit),
                       prompt: notice.kind == .maintenance ? "Es: Manutenzione programmata sabato" : "Es: Nuovo import preventivi da file",
                       error: tried && notice.cleanTitle.isEmpty ? "Inserisci un titolo" : nil)
                .overlay(alignment: .topTrailing) { counter(notice.title, NoticeDraft.titleLimit) }
            SheetField(title: "Testo (facoltativo)", text: limited(draft.body, NoticeDraft.bodyLimit),
                       prompt: "Descrivi la novità o la comunicazione…", lines: 4...10)
                .overlay(alignment: .topTrailing) { counter(notice.body, NoticeDraft.bodyLimit) }
            HStack(alignment: .top, spacing: 8) {
                FieldGroup(title: "A chi") {
                    menu {
                        Picker("A chi", selection: draft.userID) {
                            Text("Tutti gli utenti").tag(String?.none)
                            ForEach(model.store.activeUsers) { Text("\($0.name) — \($0.email)").tag(String?.some($0.id)) }
                        }
                    } label: {
                        Label(model.store.user(notice.userID)?.name ?? "Tutti gli utenti", systemImage: notice.userID == nil ? "person.3" : "person")
                    }
                }
                FieldGroup(title: "Cliccandola si apre") {
                    menu {
                        Picker("Pagina", selection: page(draft)) {
                            Text("Niente").tag("")
                            ForEach(NoticeDraft.pages, id: \.path) { Text($0.name).tag($0.path) }
                            Text("Altro indirizzo…").tag(Self.other)
                        }
                    } label: {
                        Label(notice.hasOtherLink ? "Altro indirizzo" : NoticeDraft.pages.first { $0.path == notice.link }?.name ?? "Niente",
                              systemImage: "arrow.up.forward.square")
                    }
                }
            }
            if notice.hasOtherLink {
                SheetField(title: "Indirizzo nell'app", text: draft.link, prompt: "/preventivi", error: tried ? linkError : nil, takesFocus: true)
                    .transition(.opacity)
            }
            Button(action: send) {
                Label(sendTitle, systemImage: "paperplane.fill").labelStyle(.titleAndIcon).contentTransition(.opacity).padding(.horizontal, 6)
            }
            .buttonStyle(.glassProminent)
            .controlSize(.extraLarge)
            .keyboardShortcut(.return, modifiers: .command)
            .help("Invia la notifica (⌘Invio)")
            .padding(.top, 4)
        }
    }

    private static let other = "altro"

    private func page(_ draft: Binding<NoticeDraft>) -> Binding<String> {
        Binding { draft.wrappedValue.hasOtherLink ? Self.other : draft.wrappedValue.link } set: { path in
            withAnimation(smooth) {
                draft.wrappedValue.hasOtherLink = path == Self.other
                draft.wrappedValue.link = path == Self.other ? "/" : path
            }
        }
    }

    private func menu(@ViewBuilder _ content: () -> some View, @ViewBuilder label: () -> some View) -> some View {
        Menu { content().pickerStyle(.inline).labelsHidden() } label: { label().labelStyle(.titleAndIcon).lineLimit(1) }
            .menuStyle(.button)
            .buttonStyle(.glass)
            .barControls()
            .fixedSize()
            .frame(height: 36)
    }

    private func limited(_ text: Binding<String>, _ limit: Int) -> Binding<String> {
        Binding { text.wrappedValue } set: { text.wrappedValue = String($0.prefix(limit)) }
    }

    private func counter(_ text: String, _ limit: Int) -> some View {
        Text("\(text.count)/\(limit)")
            .font(.df(.footnote))
            .monospacedDigit()
            .foregroundStyle(text.count >= limit ? AnyShapeStyle(Theme.extraInk) : AnyShapeStyle(.tertiary))
            .accessibilityLabel("\(text.count) caratteri su \(limit)")
    }

    private var linkError: String? {
        let notice = model.notice
        guard notice.hasOtherLink else { return nil }
        return notice.cleanLink.hasPrefix("/") && !notice.cleanLink.hasPrefix("//") ? nil
            : "Deve cominciare con «/», per esempio /preventivi"
    }

    /// Dice sempre a quante persone arriva, prima di inviare.
    private var sendTitle: String {
        if let user = model.store.user(model.notice.userID) { return "Invia a \(user.firstName)" }
        return "Invia a tutti (\(Format.count(model.store.activeUsers.count, "persona", "persone")))"
    }

    private func send() {
        tried = true
        guard !model.notice.cleanTitle.isEmpty, linkError == nil else { return }
        let count = model.notice.userID == nil ? model.store.activeUsers.count : 1
        tried = false
        withAnimation(smooth) {
            model.sendNotice()
            message = count == 1 ? "Notifica inviata" : "Notifica inviata a \(count) utenti"
        }
    }

    // MARK: Anteprima

    private var preview: some View {
        let notice = model.notice
        return VStack(alignment: .leading, spacing: 10) {
            Text("Anteprima").font(.df(.footnote).weight(.medium)).foregroundStyle(.secondary)
            NoticeCard(kind: notice.kind, title: notice.cleanTitle.isEmpty ? "Titolo della notifica" : notice.cleanTitle,
                       text: notice.cleanTitle.isEmpty && notice.cleanBody.isEmpty ? "Il testo della notifica apparirà qui." : notice.cleanBody,
                       hasLink: !notice.cleanLink.isEmpty)
                .opacity(notice.cleanTitle.isEmpty ? 0.75 : 1)
                .animation(Motion.resolve(Motion.snappy, reduceMotion: reduceMotion), value: notice)
            Text("Compare in alto a destra e resta nella campanella di chi la riceve.")
                .font(.df(.footnote))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct KindCard: View {
    let kind: NoticeKind
    let isSelected: Bool
    let select: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: select) {
            HStack(spacing: 12) {
                NoticeIcon(kind: kind)
                VStack(alignment: .leading, spacing: 1) {
                    Text(kind.label).font(.df(.callout).weight(.semibold)).lineLimit(1)
                    Text(kind.detail).font(.df(.footnote)).foregroundStyle(.secondary).lineLimit(2).multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
            }
            .padding(9)
            .frame(maxHeight: .infinity)
            .background(isSelected ? AnyShapeStyle(kind.color.opacity(0.1)) : AnyShapeStyle(Theme.cardFill), in: .rect(cornerRadius: 14))
            .background(.primary.opacity(hovering ? 0.04 : 0), in: .rect(cornerRadius: 14))
            .overlay {
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(isSelected ? kind.color : Theme.hairline, lineWidth: isSelected ? 1.5 : 0.5)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

struct NoticeIcon: View {
    let kind: NoticeKind
    var size: CGFloat = 38

    var body: some View {
        Image(systemName: kind.symbol)
            .font(.system(size: size * 0.42, weight: .medium))
            .foregroundStyle(kind.color)
            .contentTransition(.symbolEffect(.replace))
            .frame(width: size, height: size)
            .background(kind.color.opacity(0.14), in: .rect(cornerRadius: 10))
            .accessibilityHidden(true)
    }
}

/// La notifica, uguale nell'anteprima e quando arriva.
struct NoticeCard: View {
    let kind: NoticeKind
    let title: String
    let text: String
    var hasLink = false
    var open: (() -> Void)?
    var close: (() -> Void)?

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            NoticeIcon(kind: kind)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    Text(kind.label).foregroundStyle(kind.color)
                    Text("· Adesso").foregroundStyle(.secondary)
                }
                .font(.df(.footnote).weight(.medium))
                Text(title).font(.df(.callout).weight(.semibold))
                if !text.isEmpty { Text(text).font(.df(.callout)).foregroundStyle(.secondary).lineLimit(3) }
                if hasLink {
                    HStack(spacing: 3) {
                        Text("Apri")
                        Image(systemName: "arrow.up.right").font(.system(size: 10, weight: .semibold))
                    }
                    .font(.df(.footnote).weight(.semibold))
                    .foregroundStyle(Color.accentColor)
                    .padding(.top, 3)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            if let close {
                Button("Chiudi", systemImage: "xmark", action: close).buttonStyle(RowIconButtonStyle())
            }
        }
        .padding(12)
        .contentShape(.rect(cornerRadius: 22))
        .onTapGesture { open?() }
        .glassEffect(.regular, in: .rect(cornerRadius: 22))
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: "Apri") { open?() }
    }
}

/// La notifica appena arrivata: entra da destra e dopo qualche secondo se ne va.
struct IncomingNotice: ViewModifier {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.overlay(alignment: .topTrailing) {
            if let notice = model.incomingNotice {
                NoticeCard(kind: notice.kind, title: notice.cleanTitle, text: notice.cleanBody, hasLink: !notice.cleanLink.isEmpty,
                           open: { hide(); model.openPage(notice.cleanLink) }, close: hide)
                    .frame(width: 340)
                    .padding(16)
                    .transition(reduceMotion ? .opacity : .move(edge: .trailing).combined(with: .opacity))
                    .task(id: notice) {
                        try? await Task.sleep(for: .seconds(6))
                        if !Task.isCancelled { hide() }
                    }
            }
        }
    }

    private func hide() { withAnimation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion)) { model.incomingNotice = nil } }
}
