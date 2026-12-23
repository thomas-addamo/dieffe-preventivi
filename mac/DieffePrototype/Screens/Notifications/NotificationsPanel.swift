import SwiftUI

/// La campanella, con le regole di oggi (`NotificationBell.tsx`): un clic segna
/// come letta e apre la pagina giusta, la × elimina.
struct NotificationsPanel: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var contentHeight: CGFloat = 0

    private var store: DataStore { model.store }

    var body: some View {
        let items = store.myNotifications
        let unread = store.unreadCount
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Text("Notifiche").font(.df(.headline)).accessibilityAddTraits(.isHeader)
                if unread > 0 {
                    Text(unread == 1 ? "1 nuova" : "\(unread) nuove")
                        .font(.df(.caption).weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(Theme.accentInk)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(Color.accentColor.opacity(0.14), in: .capsule)
                        .transition(.opacity)
                }
                Spacer(minLength: 0)
                if unread > 0 {
                    Button("Segna tutte lette") { animate { store.markAllRead() } }
                        .buttonStyle(.link)
                        .font(.df(.footnote).weight(.medium))
                        .transition(.opacity)
                }
            }
            .padding(.horizontal, 20)
            .frame(height: 48)
            Divider()
            if items.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "bell.slash").font(.system(size: 26)).foregroundStyle(.tertiary).padding(.bottom, 4)
                    Text("Nessuna notifica").font(.df(.headline))
                    Text("Ti avviseremo qui quando succede qualcosa.").font(.df(.callout)).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 210)
                .transition(.opacity)
            } else {
                ScrollView {
                    VStack(spacing: 2) {
                        ForEach(items) { item in
                            NotificationRow(item: item) { open(item) } markRead: { animate { store.markRead(item.id) } } delete: {
                                animate { store.deleteNotification(item.id) }
                            }
                            .transition(.opacity)
                        }
                    }
                    .padding(8)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
                }
                .scrollBounceBehavior(.basedOnSize)
                .frame(height: min(max(contentHeight, 60), 430))
                .clipped()
            }
        }
        .frame(width: 400)
    }

    private func animate(_ change: () -> Void) {
        withAnimation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion), change)
    }

    private func open(_ item: NotificationRecord) {
        guard !item.link.isEmpty else { return animate { store.markRead(item.id) } }
        store.markRead(item.id)
        model.showNotifications = false
        model.openPage(item.link)
    }
}

private struct NotificationRow: View {
    let item: NotificationRecord
    let open: () -> Void
    let markRead: () -> Void
    let delete: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: open) {
            HStack(alignment: .top, spacing: 12) {
                NoticeIcon(kind: item.kind, size: 36)
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title)
                        .font(.df(.callout).weight(item.isRead ? .regular : .semibold))
                        .lineLimit(2)
                    if !item.body.isEmpty {
                        Text(item.body).font(.df(.footnote)).foregroundStyle(.secondary).lineLimit(2)
                    }
                    Text(Format.ago(item.date)).font(.df(.caption)).foregroundStyle(.secondary).padding(.top, 1)
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                // Il posto della × e del pallino: resta loro, così il testo non si sposta.
                Color.clear.frame(width: 22, height: 1)
            }
            .padding(12)
            .background(item.isRead ? .clear : Color.accentColor.opacity(0.07), in: .rect(cornerRadius: 12))
            .background(.primary.opacity(hovering ? 0.055 : 0), in: .rect(cornerRadius: 12))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .overlay(alignment: .topTrailing) {
            ZStack {
                if hovering {
                    Button("Elimina notifica", systemImage: "xmark", action: delete)
                        .buttonStyle(RowIconButtonStyle())
                        .help("Elimina")
                } else if !item.isRead {
                    Circle().fill(Color.accentColor).frame(width: 8, height: 8)
                }
            }
            .frame(width: 26, height: 26)
            .padding(8)
        }
        .onHover { hovering = $0 }
        .contextMenu {
            if !item.link.isEmpty { Button("Apri", systemImage: "arrow.up.forward.square", action: open) }
            if !item.isRead { Button("Segna come letta", systemImage: "checkmark.circle", action: markRead) }
            Divider()
            Button("Elimina", systemImage: "trash", role: .destructive, action: delete)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(item.isRead ? "" : "Da leggere. ")\(item.kind.label). \(item.title). \(item.body) \(Format.ago(item.date))")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(.default, open)
        .accessibilityAction(named: "Elimina", delete)
    }
}
