import SwiftUI

/// L'avviso che vale per tutta l'app: di solito, una modifica che il server non ha preso.
/// Resta più di un messaggio breve, e si può chiudere.
private struct AppNotice: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let account = Account.shared

    func body(content: Content) -> some View {
        content.overlay(alignment: .bottom) {
            if let text = account.notice {
                HStack(spacing: 12) {
                    Image(systemName: Connection.shared.isOffline ? "wifi.slash" : "exclamationmark.circle.fill").foregroundStyle(Theme.extraInk)
                    Text(text).font(.df(.callout)).fixedSize(horizontal: false, vertical: true)
                    Button("Chiudi", systemImage: "xmark", action: hide).buttonStyle(RowIconButtonStyle())
                }
                .padding(.leading, 16)
                .padding(.trailing, 8)
                .padding(.vertical, 9)
                .frame(maxWidth: 520)
                .fixedSize(horizontal: false, vertical: true)
                .glassEffect(.regular, in: .rect(cornerRadius: 20))
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
                .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .bottom)))
                .task(id: text) {
                    try? await Task.sleep(for: .seconds(7))
                    if !Task.isCancelled { hide() }
                }
            }
        }
        .animation(Motion.resolve(Motion.glass, reduceMotion: reduceMotion), value: account.notice)
    }

    private func hide() { account.notice = nil }
}

extension View {
    func appNotice() -> some View { modifier(AppNotice()) }
}

/// Un preventivo che sta arrivando dal server.
struct QuoteLoader: View {
    @Environment(AppModel.self) private var model
    let id: String
    @State private var problem: String?
    @State private var isSlow = false

    var body: some View {
        VStack(spacing: 14) {
            if let problem {
                Image(systemName: "doc.text").font(.system(size: 30)).foregroundStyle(.tertiary)
                Text(problem).font(.df(.callout)).foregroundStyle(.secondary).multilineTextAlignment(.center)
                Button("Riprova") { Task { await load() } }.buttonStyle(.glass)
            } else if isSlow {
                ProgressView()
            }
        }
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.pageFill)
        .navigationTitle(model.quote(id)?.title ?? "Preventivo")
        .navigationSubtitle(model.quote(id)?.code ?? "")
        .toolbar {
            ToolbarItem(placement: .navigation) {
                Button("Preventivi", systemImage: "chevron.left") { model.select(model.quote(id)?.isExtra == true ? .extra : .preventivi) }
                    .help("Torna all'elenco")
            }
            PageToolbar()
        }
        .task { await load() }
        .task {
            // Di solito arriva subito: la rotella lampeggerebbe e basta.
            try? await Task.sleep(for: .milliseconds(350))
            withAnimation(Motion.smooth) { isSlow = true }
        }
    }

    private func load() async {
        problem = nil
        do { try await model.store.openEditor(id) } catch is CancellationError {} catch { problem = error.localizedDescription }
    }
}
