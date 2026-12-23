import SwiftUI
import UniformTypeIdentifiers

/// La pagina Audit log (PROGETTO.md §7.14): un registro, quindi la tabella del Mac
/// con le colonne ordinabili. Scegli un evento e a destra si apre il dettaglio.
struct AuditScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    struct Row: Identifiable {
        let record: AuditRecord
        let user: String
        var id: String { record.id }
        var date: Date { record.date }
        var action: String { record.kind.label }
        var subject: String { record.subject }

        func matches(_ search: String) -> Bool {
            search.isEmpty || [user, action, record.action, subject, record.entityID].contains { $0.localizedStandardContains(search) }
        }
    }

    @State private var action: String?
    /// "" = il sistema, senza un utente.
    @State private var userID: String?
    @State private var selected: Row.ID?
    @State private var order = [KeyPathComparator(\Row.date, order: .reverse)]
    @State private var message: String?

    private var all: [Row] {
        model.store.audit.map { Row(record: $0, user: $0.userID == nil ? "Sistema" : model.store.user($0.userID)?.name ?? "Utente eliminato") }
    }

    var body: some View {
        let search = model.searchText.trimmingCharacters(in: .whitespaces)
        let rows = all.filter { row in
            (action == nil || row.record.action == action) && (userID == nil || (row.record.userID ?? "") == userID) && row.matches(search)
        }.sorted(using: order)
        Table(rows, selection: $selected, sortOrder: $order) {
            TableColumn("Data e ora", value: \.date) { row in
                Text(Format.moment(row.date)).monospacedDigit().foregroundStyle(.secondary)
            }
            .width(min: 140, ideal: 156, max: 200)
            TableColumn("Utente", value: \.user) { row in
                Text(row.user).foregroundStyle(row.record.userID == nil ? .secondary : .primary)
            }
            .width(min: 100, ideal: 150)
            TableColumn("Azione", value: \.action) { row in
                Label {
                    Text(row.action).fontWeight(.medium)
                } icon: {
                    KindIcon(kind: row.record.kind)
                }
            }
            .width(min: 180, ideal: 300)
            TableColumn("Riguarda", value: \.subject) { row in Text(row.subject) }
                .width(min: 100, ideal: 180)
        }
        .tableStyle(.inset)
        .alternatingRowBackgrounds(.disabled)
        .scrollContentBackground(.hidden)
        .font(.df(.callout))
        .environment(\.defaultMinListRowHeight, 34)
        .overlay {
            if rows.isEmpty {
                ContentUnavailableView {
                    Label("Nessun evento trovato", systemImage: "list.bullet.clipboard")
                } actions: {
                    Button("Mostra tutti") {
                        (action, userID) = (nil, nil)
                        model.searchText = ""
                    }
                    .buttonStyle(.glass)
                    .controlSize(.large)
                }
            }
        }
        .safeAreaBar(edge: .top) {
            // 6 in meno: le colonne della tabella cominciano lì.
            bar(rows).padding(.horizontal, Theme.pageMargin - 6).padding(.vertical, 10)
        }
        .inspector(isPresented: Binding { selected != nil } set: { if !$0 { selected = nil } }) {
            Group {
                if let row = rows.first(where: { $0.id == selected }) {
                    AuditDetail(row: row, user: model.store.user(row.record.userID)) { selected = nil }
                }
            }
            .inspectorColumnWidth(min: 260, ideal: 300, max: 380)
        }
        .onChange(of: rows.map(\.id)) { _, ids in if let selected, !ids.contains(selected) { self.selected = nil } }
        .onExitCommand { selected = nil }
        .toast($message)
    }

    private func bar(_ rows: [Row]) -> some View {
        HStack(spacing: 8) {
            Menu {
                Picker("Azione", selection: $action) {
                    Text("Tutte le azioni").tag(String?.none)
                    ForEach(actions, id: \.self) { Text(AuditRecord.kinds[$0]?.label ?? $0).tag(String?.some($0)) }
                }
                .pickerStyle(.inline)
            } label: {
                Label(action.map { AuditRecord.kinds[$0]?.label ?? $0 } ?? "Tutte le azioni", systemImage: "line.3.horizontal.decrease")
                    .labelStyle(.titleAndIcon)
            }
            .help("Mostra una sola azione")
            Menu {
                Picker("Utente", selection: $userID) {
                    Text("Tutti gli utenti").tag(String?.none)
                    ForEach(model.store.users) { Text($0.name).tag(String?.some($0.id)) }
                    Text("Sistema").tag(String?.some(""))
                }
                .pickerStyle(.inline)
            } label: {
                Label(userID.map { $0.isEmpty ? "Sistema" : model.store.user($0)?.name ?? "" } ?? "Tutti gli utenti", systemImage: "person")
                    .labelStyle(.titleAndIcon)
            }
            .help("Mostra una sola persona")
            Spacer(minLength: 8)
            if rows.count != model.store.audit.count {
                Text(Format.count(rows.count, "evento", "eventi")).monospacedDigit().foregroundStyle(.secondary)
                    .contentTransition(.numericText(value: Double(rows.count)))
            }
            Button("Esporta CSV", systemImage: "square.and.arrow.up") { export(rows) }
                .disabled(rows.isEmpty)
                .help("Salva gli eventi che vedi in un file")
        }
        .menuStyle(.button)
        .buttonStyle(.glass)
        .barControls()
        .lineLimit(1)
        .animation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion), value: rows.count)
    }

    /// Solo le azioni che nel registro ci sono davvero.
    private var actions: [String] {
        Set(model.store.audit.map(\.action)).sorted { (AuditRecord.kinds[$0]?.label ?? $0) < (AuditRecord.kinds[$1]?.label ?? $1) }
    }

    private func export(_ rows: [Row]) {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "audit-log-\(Date.now.formatted(.iso8601.year().month().day())).csv"
        panel.allowedContentTypes = [.commaSeparatedText]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try Data(Self.csv(rows).utf8).write(to: url)
            message = "Registro esportato"
        } catch {
            message = "Non riesco a salvare il file qui"
        }
    }

    /// Le colonne del file di oggi.
    private static func csv(_ rows: [Row]) -> String {
        let lines = [["Data/Ora", "Utente", "Azione", "Entità", "ID entità"]]
            + rows.map { [Format.moment($0.date), $0.user, $0.action, $0.subject, $0.record.entityID] }
        return "\u{FEFF}" + lines.map { $0.map { "\"\($0.replacing("\"", with: "\"\""))\"" }.joined(separator: ",") }.joined(separator: "\n")
    }
}

/// Colorata; bianca sulla riga selezionata, che è blu piena.
private struct KindIcon: View {
    @Environment(\.backgroundProminence) private var prominence
    let kind: AuditRecord.Kind

    var body: some View {
        Image(systemName: kind.symbol).foregroundStyle(prominence == .increased ? .white : kind.color).frame(width: 20)
    }
}

/// Il dettaglio dell'evento scelto: le frecce scorrono il registro e lui segue.
private struct AuditDetail: View {
    let row: AuditScreen.Row
    let user: UserRecord?
    let close: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .top) {
                    Image(systemName: row.record.kind.symbol)
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(row.record.kind.color)
                        .frame(width: 42, height: 42)
                        .background(row.record.kind.color.opacity(0.13), in: .rect(cornerRadius: 11))
                    Spacer()
                    Button("Chiudi", systemImage: "xmark", action: close).buttonStyle(RowIconButtonStyle()).help("Chiudi (Esc)")
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(row.action).font(.df(.title3).weight(.semibold)).fixedSize(horizontal: false, vertical: true)
                    Text(Format.moment(row.date)).font(.df(.callout)).monospacedDigit().foregroundStyle(.secondary)
                }
                HStack(spacing: 10) {
                    UserAvatar(user: user, size: 32)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(row.user).font(.df(.callout).weight(.medium))
                        Text(user?.email ?? "Lo fa l'app da sola").font(.df(.footnote)).foregroundStyle(.secondary)
                    }
                }
                Divider()
                field("Riguarda", row.subject)
                ForEach(row.record.changes, id: \.self) { field($0.name, $0.value) }
                Divider()
                field("Codice dell'azione", row.record.action, isMono: true)
                field("ID", row.record.entityID, isMono: true)
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .id(row.id)
            .transition(.opacity)
        }
        .animation(Motion.snappy, value: row.id)
    }

    private func field(_ title: String, _ value: String, isMono: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.df(.footnote)).foregroundStyle(.secondary)
            Text(value).font(isMono ? .system(size: 12.5, design: .monospaced) : .df(.callout)).textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
