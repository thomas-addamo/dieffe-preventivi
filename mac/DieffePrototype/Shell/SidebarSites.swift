import SwiftUI

/// L'elenco dei cantieri dentro la barra laterale, come nell'app di oggi
/// (`Sidebar.tsx`, «Pannello 2b»): Dashboard, ricerca, i cantieri attivi con
/// l'avanzamento e, chiusi in fondo, quelli in attesa.
struct SidebarSites: View {
    private enum Field { case search, list }

    @Environment(AppModel.self) private var model
    @State private var search = ""
    @AppStorage("sidebar.pendingSitesExpanded") private var showsPending = false
    @FocusState private var focus: Field?
    @State private var pick: KeepsFocus<Field>.Pick?
    let close: () -> Void

    var body: some View {
        let found = model.store.siteEntries.filter { $0.matches(search) }.sorted(by: SiteEntry.byAttention)
        let active = found.filter(\.isActive), pending = found.filter(\.isPending)

        ScrollViewReader { scroll in
            List(selection: Binding { model.selection } set: { choose($0, from: .list) }) {
                if search.isEmpty {
                    HStack(spacing: SidebarMetrics.iconTextSpacing) {
                        Image(systemName: "square.grid.2x2")
                            .font(.system(size: SidebarMetrics.iconPointSize))
                            .foregroundStyle(.secondary)
                            .frame(width: SidebarMetrics.iconColumn)
                        Text("Dashboard")
                    }
                    .tag(SidebarItem.section(.cantieri))
                    .help("Numeri, mappa ed elenco dei cantieri")
                }
                Section { rows(active) }
                if !pending.isEmpty {
                    // Mentre si cerca il gruppo è aperto: i risultati si vedono.
                    Section(isExpanded: Binding { showsPending || !search.isEmpty } set: { showsPending = $0 }) {
                        rows(pending)
                    } header: {
                        Text("In attesa (\(pending.count))").font(.df(size: 12.5, weight: .semibold, relativeTo: .caption))
                    }
                }
            }
            .listStyle(.sidebar)
            .font(.df(.body))
            .focused($focus, equals: .list)
            .overlay { if found.allSatisfy({ $0.archive != nil }) { empty } }
            .safeAreaBar(edge: .top, spacing: 0) {
                SideListTop(title: "Cantieri", count: active.count, prompt: "Cerca cantiere", search: $search,
                            focus: $focus, field: .search, close: close,
                            submit: { if let first = active.first ?? pending.first { choose(.site(first.id), from: .search) } },
                            moveDown: { focus = .list })
            }
            .modifier(KeepsFocus(focus: $focus, pick: pick))
            .onKeyPress(.leftArrow) {
                guard focus == .list else { return .ignored }
                close()
                return .handled
            }
            .onExitCommand { if search.isEmpty { close() } else { search = "" } }
            .onAppear {
                if case .site(let id) = model.selection { scroll.scrollTo(id, anchor: .center) }
                focus = .list
            }
        }
    }

    private func rows(_ sites: [SiteEntry]) -> some View {
        ForEach(sites) { site in
            SidebarSiteRow(entry: site).tag(SidebarItem.site(site.id))
        }
    }

    private var empty: some View {
        Text(model.store.sites.isEmpty ? "Nessun cantiere" : "Nessun risultato")
            .font(.df(.callout))
            .foregroundStyle(.secondary)
    }

    private func choose(_ item: SidebarItem?, from field: Field) {
        guard let item else { return }
        pick = .init(field: field)
        // Un cantiere si apre sempre su «Avanzamento».
        if case .site(let id) = item { model.openSite(id) } else { model.selection = item }
    }
}

private struct SidebarSiteRow: View {
    @Environment(AppModel.self) private var model
    let entry: SiteEntry

    var body: some View {
        let metrics = entry.metrics
        Content(entry: entry, metrics: metrics)
            .help("\(entry.record.name)\n\(entry.clientName) · \(metrics.health.label)")
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(entry.record.name), \(metrics.health.label), \(Int(metrics.progress.rounded())) per cento\(metrics.toInvoice > 0 ? ", SAL da fatturare" : "")")
            .contextMenu {
                Button("Apri", systemImage: "hammer") { model.openSite(entry.id) }
                OpenInTabButton(id: entry.id)
            }
    }
}

/// Sta dentro la riga: solo da qui si sa se la riga è accesa in blu.
private struct Content: View {
    @Environment(\.backgroundProminence) private var prominence
    let entry: SiteEntry
    let metrics: SiteMetrics

    var body: some View {
        // Sulla riga accesa in blu i colori si perderebbero: diventano bianchi.
        let color: Color = prominence == .increased ? .white : metrics.health.color
        HStack(alignment: .firstTextBaseline, spacing: SidebarMetrics.iconTextSpacing) {
            Circle().fill(color)
                .frame(width: 7, height: 7)
                .frame(width: SidebarMetrics.iconColumn)
                .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 4.5 }
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(entry.record.name).lineLimit(1)
                    Spacer(minLength: 0)
                    if entry.isActive {
                        Text("\(Int(metrics.progress.rounded()))%")
                            .font(.df(size: 12, relativeTo: .caption))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                }
                if entry.isActive {
                    HStack(spacing: 7) {
                        ProgressLine(value: metrics.progress, color: color, height: 4)
                        if metrics.toInvoice > 0 {
                            Circle().fill(prominence == .increased ? .white : .orange).frame(width: 6, height: 6).help("SAL da fatturare")
                        }
                    }
                } else {
                    Text("\(entry.clientName) · in attesa")
                        .font(.df(size: 12, relativeTo: .caption))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        }
        .padding(.vertical, 4)
    }
}
