import SwiftUI

/// La pagina Cantieri (PROGETTO.md §7.7), come oggi: i numeri, la mappa con
/// accanto i prossimi giorni e i consigli, poi l'elenco a tutta larghezza.
///
///     Da fatturare │ Lavori in corso │ Fatturato │ In ritardo
///     ┌────────────── mappa ──────────────┐  Prossimi 7 giorni
///     │        (43)      (56)             │  ▏Consegna gres…
///     │  ● In tempo ● A rischio …     − + │  Consigli dell'IA
///     └───────────────────────────────────┘  ● Recupera il ritardo…
///     [Attivi 5] [In attesa 3] [Tutti 8] [Archivio 4]
///     │ Ristrutturazione completa…  In ritardo   ▬▬▬▬|▬  46%            › │
///
/// Un clic sceglie il cantiere e lo mostra sulla mappa; doppio clic, Invio o
/// la freccia lo aprono. Mentre si cerca restano solo i risultati.
struct SitesScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private enum Filter: String, CaseIterable {
        case active = "Attivi", pending = "In attesa", all = "Tutti", archive = "Archivio"

        func includes(_ entry: SiteEntry) -> Bool {
            switch self {
            case .active: entry.isActive
            case .pending: entry.isPending
            case .all: entry.archive == nil
            case .archive: entry.archive != nil
            }
        }
    }

    @State private var showsAllEvents = false
    @State private var filter = Filter.active
    @State private var selected: String?
    @State private var width: CGFloat = 1100
    @FocusState private var listFocused: Bool
    @Namespace private var glass

    private var isSearching: Bool { !model.searchText.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        @Bindable var model = model
        let all = model.store.siteEntries
        let found = all.filter { $0.matches(model.searchText) }
        let sites = found.filter(filter.includes).sorted(by: filter == .archive ? SiteEntry.byArchiveDate : SiteEntry.byAttention)
        let order = sites.map(\.id)

        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if all.isEmpty {
                        nothing
                    } else {
                        if !isSearching {
                            numbers(all.filter { $0.archive == nil }).padding(.bottom, 18).id("top")
                            overview(all, sites).padding(.bottom, 24)
                        }
                        filters(found).padding(.bottom, 12)
                        if sites.isEmpty { emptyList } else { rows(sites, proxy) }
                    }
                }
                .padding(.horizontal, Theme.pageMargin)
                .padding(.top, 14)
                .padding(.bottom, 32)
                .animation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion), value: order)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
                .pageEntrance()
            }
            .scrollEdgeEffectStyle(.soft, for: .top)
            .focusable()
            .focusEffectDisabled()
            .focused($listFocused)
            .onKeyPress(.upArrow, phases: [.down, .repeat]) { _ in move(-1, in: order, proxy) }
            .onKeyPress(.downArrow, phases: [.down, .repeat]) { _ in move(1, in: order, proxy) }
            .onKeyPress(.return) {
                guard let selected else { return .ignored }
                model.openSite(selected)
                return .handled
            }
            .onKeyPress(.escape) {
                guard selected != nil else { return .ignored }
                select(nil)
                return .handled
            }
        }
        .onChange(of: order) { _, order in if let selected, !order.contains(selected) { self.selected = nil } }
        .toast($model.sitesMessage)
    }

    // MARK: Numeri

    private func numbers(_ sites: [SiteEntry]) -> some View {
        let active = sites.filter(\.isActive)
        let sum = { (value: KeyPath<SiteMetrics, Double>) in active.reduce(0) { $0 + $1.metrics[keyPath: value] } }
        let toInvoice = sum(\.toInvoice), invoiced = sum(\.invoiced), milestones = sum(\.milestonesTotal)
        let late = active.filter { $0.metrics.health == .late }
        let percent = milestones > 0 ? invoiced / milestones * 100 : 0
        return FigureStrip(items: [
            .init(label: "Da fatturare adesso", value: Format.currency(toInvoice), detail: "SAL raggiunti, non ancora fatturati (+ IVA)",
                  tone: toInvoice > 0 ? Theme.extraInk : .primary),
            .init(label: "Lavori in corso", value: Format.currency(sum(\.contractNet)),
                  detail: "\(Format.count(active.count, "cantiere attivo", "cantieri attivi")), imponibile"),
            .init(label: "Fatturato", value: Format.currency(invoiced),
                  detail: "\(Int(percent.rounded()))% dei SAL · da incassare \(Format.currency(sum(\.toCollect)))", bar: .init(value: percent)),
            .init(label: "Cantieri in ritardo", value: "\(late.count)",
                  detail: late.isEmpty ? "Tutti nei tempi previsti" : "Costo stimato del ritardo: \(Format.currency(late.reduce(0) { $0 + $1.metrics.delayCost }))",
                  tone: late.isEmpty ? SiteHealth.onTrack.ink : SiteHealth.late.ink),
        ])
    }

    // MARK: Mappa, prossimi giorni, consigli

    private func overview(_ all: [SiteEntry], _ shown: [SiteEntry]) -> some View {
        HStack(alignment: .top, spacing: 28) {
            SitesMap(sites: shown, selection: Binding { selected } set: { select($0) })
                .frame(maxWidth: .infinity, minHeight: 400, maxHeight: .infinity)
            VStack(alignment: .leading, spacing: 22) {
                upcoming(all.filter { $0.archive == nil })
                advice(all.filter(\.isActive))
            }
            .frame(width: max(250, width * 0.29), alignment: .topLeading)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func upcoming(_ sites: [SiteEntry]) -> some View {
        let today = Day.today
        let events = sites.flatMap { site in site.record.events.map { (site: site, event: $0) } }
            .filter { $0.event.lastDay >= today && $0.event.day <= today + 7 }
            .sorted { $0.event.day < $1.event.day }
        let isLong = events.count > 4
        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                PageHeading(text: "Prossimi 7 giorni", symbol: "calendar")
                Spacer(minLength: 4)
                if isLong {
                    // Quattro bastano a colpo d'occhio: così l'elenco dei cantieri resta vicino.
                    Button(showsAllEvents ? "Mostra meno" : "Tutti (\(events.count))") {
                        withAnimation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion)) { showsAllEvents.toggle() }
                    }
                    .buttonStyle(.link)
                    .font(.df(.callout))
                }
            }
            .padding(.bottom, 2)
            if events.isEmpty {
                Text("Nessun evento in calendario.").font(.df(.callout)).foregroundStyle(.secondary)
            }
            ForEach(showsAllEvents ? events : Array(events.prefix(4)), id: \.event.id) { site, event in
                Button { model.openSite(site.id, tab: .calendar) } label: {
                    HStack(spacing: 10) {
                        Capsule().fill(event.kind.color).frame(width: 4, height: 34)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(event.title).font(.df(.callout).weight(.semibold))
                            Text("\(Day.short(event.day)) · \(event.kind.label) · \(site.record.name)")
                                .font(.df(.footnote))
                                .foregroundStyle(.secondary)
                        }
                        .lineLimit(1)
                        Spacer(minLength: 0)
                    }
                }
                .buttonStyle(SoftRowButtonStyle())
                .help("\(event.title)\n\(site.record.name)")
            }
        }
    }

    private func advice(_ sites: [SiteEntry]) -> some View {
        let tips = sites.compactMap { site in
            site.record.advice.min { $0.priority.rawValue < $1.priority.rawValue }.map { (site: site, advice: $0) }
        }
        .sorted { $0.advice.priority.rawValue < $1.advice.priority.rawValue }
        .prefix(2)
        return VStack(alignment: .leading, spacing: 4) {
            PageHeading(text: "Consigli dell'IA", symbol: "sparkles").padding(.bottom, 2)
            if tips.isEmpty {
                Text("I consigli compaiono aprendo i cantieri attivi: l'IA li prepara sui loro dati reali.")
                    .font(.df(.callout))
                    .foregroundStyle(.secondary)
            }
            ForEach(tips, id: \.site.id) { site, advice in
                Button { model.openSite(site.id, tab: .notes) } label: {
                    AdviceText(advice: advice, site: site.record.name, lines: 2)
                }
                .buttonStyle(SoftRowButtonStyle())
                .help(advice.body)
            }
        }
    }

    // MARK: Elenco

    private func filters(_ found: [SiteEntry]) -> some View {
        GlassEffectContainer(spacing: 6) {
            HStack(spacing: 6) {
                ForEach(Filter.allCases, id: \.self) { item in
                    GlassFilterChip(title: item.rawValue, count: found.filter(item.includes).count,
                                    isSelected: filter == item, id: item.rawValue, namespace: glass) {
                        withAnimation(Motion.resolve(Motion.glass, reduceMotion: reduceMotion)) { filter = item }
                    }
                }
            }
        }
    }

    private func rows(_ sites: [SiteEntry], _ proxy: ScrollViewProxy) -> some View {
        LazyVStack(spacing: 0) {
            ForEach(Array(sites.enumerated()), id: \.element.id) { index, site in
                VStack(spacing: 0) {
                    if index > 0 {
                        Divider().padding(.horizontal, 12)
                            .opacity(selected == site.id || selected == sites[index - 1].id ? 0 : 1)
                    }
                    RowShell(isSelected: selected == site.id) {
                        SiteRow(entry: site, compact: width < SiteRow.compactWidth) { model.openSite(site.id) }
                    }
                    .onTapGesture(count: 2) { model.openSite(site.id) }
                    .simultaneousGesture(TapGesture().onEnded { showOnMap(site.id, proxy) })
                    .contextMenu { menu(site, proxy) }
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(selected == site.id ? [.isButton, .isSelected] : .isButton)
                    .accessibilityAction { model.openSite(site.id) }
                }
                .id(site.id)
                .transition(.opacity)
            }
        }
        .listCard()
    }

    @ViewBuilder
    private func menu(_ site: SiteEntry, _ proxy: ScrollViewProxy) -> some View {
        Button("Apri cantiere", systemImage: "hammer") { model.openSite(site.id) }
        OpenInTabButton(id: site.id)
        Button("Mostra sulla mappa", systemImage: "map") { showOnMap(site.id, proxy) }
            .disabled(site.place == nil || isSearching)
        Divider()
        Button("Calendario", systemImage: "calendar") { model.openSite(site.id, tab: .calendar) }
        Button("Note", systemImage: "note.text") { model.openSite(site.id, tab: .notes) }
        Divider()
        Button("Indicazioni stradali", systemImage: "arrow.triangle.turn.up.right.diamond") { ClientLinks.directions(to: site.record) }
            .disabled(site.record.address == nil)
    }

    private func select(_ id: String?) {
        withAnimation(Motion.resolve(Motion.snappy, reduceMotion: reduceMotion)) { selected = id }
    }

    /// Come oggi: si sceglie la riga e la pagina torna su, alla mappa.
    private func showOnMap(_ id: String, _ proxy: ScrollViewProxy) {
        listFocused = true
        select(id)
        guard !isSearching, model.store.siteEntry(id)?.place != nil else { return }
        withAnimation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion)) { proxy.scrollTo("top", anchor: .top) }
    }

    private func move(_ step: Int, in order: [String], _ proxy: ScrollViewProxy) -> KeyPress.Result {
        guard !order.isEmpty else { return .ignored }
        let current = selected.flatMap(order.firstIndex)
        let next = order[current.map { min(max($0 + step, 0), order.count - 1) } ?? (step > 0 ? 0 : order.count - 1)]
        withAnimation(Motion.resolve(Motion.snappy, reduceMotion: reduceMotion)) {
            selected = next
            proxy.scrollTo(next)
        }
        return .handled
    }

    // MARK: Niente da mostrare

    private var nothing: some View {
        ContentUnavailableView("Nessun cantiere", systemImage: "hammer",
                               description: Text("I cantieri nascono da soli quando un preventivo viene inviato o accettato."))
            .frame(maxWidth: .infinity)
            .padding(.top, 40)
    }

    private var emptyList: some View {
        Group {
            if isSearching {
                ContentUnavailableView.search(text: model.searchText)
            } else if filter == .archive {
                ContentUnavailableView("Archivio vuoto", systemImage: "archivebox",
                                       description: Text("Qui finiscono i cantieri con i lavori conclusi e quelli il cui preventivo torna indietro."))
            } else {
                ContentUnavailableView("Nessun cantiere", systemImage: "hammer",
                                       description: Text(filter == .pending ? "Nessun preventivo inviato aspetta risposta." : "Nessun lavoro in corso."))
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 16)
    }
}

struct OpenInTabButton: View {
    @Environment(\.openWindow) private var openWindow
    let id: String

    var body: some View {
        Button("Apri in una nuova scheda", systemImage: "plus.rectangle.on.rectangle") { openWindow(id: "main", value: id) }
    }
}

// MARK: - Riga

/// Chi e dove a sinistra; a destra l'avanzamento e le tre cifre di oggi.
struct SiteRow: View {
    let entry: SiteEntry
    var compact = false
    let open: () -> Void

    /// Sotto questa larghezza la parte destra si stringe.
    static let compactWidth: CGFloat = 960

    var body: some View {
        HStack(spacing: 18) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(entry.record.name).font(.df(.body).weight(.semibold)).lineLimit(1)
                    SiteStateBadge(entry: entry)
                }
                HStack(spacing: 5) {
                    Image(systemName: "mappin.and.ellipse").font(.system(size: 11)).accessibilityHidden(true)
                    Text("\(entry.clientName) · \(entry.record.address ?? "Indirizzo mancante")").lineLimit(1)
                    if entry.record.address != nil, entry.place == nil {
                        Text("· posizione non trovata").foregroundStyle(Theme.extraInk).fixedSize()
                    }
                }
                .font(.df(.callout))
                .foregroundStyle(.secondary)
                HStack(spacing: 5) { ForEach(entry.quotes) { QuoteCodeTag(quote: $0) } }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Group {
                if entry.isPending { waiting } else { numbers }
            }
            .frame(width: compact ? 300 : 400, alignment: .leading)

            Button("Apri \(entry.record.name)", systemImage: "chevron.right", action: open)
                .buttonStyle(RowIconButtonStyle())
                .help("Apri cantiere")
        }
        .padding(.vertical, 10)
        .padding(.leading, 12)
        .padding(.trailing, 8)
        .contentShape(.rect)
    }

    private var waiting: some View {
        Text("Preventivo inviato · \(Format.currency(entry.quotes.reduce(0) { $0 + $1.total })) + IVA. Diventa attivo quando viene accettato.")
            .font(.df(.callout))
            .monospacedDigit()
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var numbers: some View {
        let metrics = entry.metrics
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                ProgressLine(value: metrics.progress, expected: entry.isActive ? metrics.expected : nil,
                             color: entry.archive == nil ? metrics.health.color : SiteHealth.done.color)
                Text("\(Int(metrics.progress.rounded()))%")
                    .font(.df(.callout).weight(.bold))
                    .monospacedDigit()
                    .frame(width: 42, alignment: .trailing)
            }
            HStack(alignment: .top, spacing: 10) {
                figure("Fatturato", Format.currency(metrics.invoiced))
                figure("Da fatturare", Format.currency(metrics.toInvoice), metrics.toInvoice > 0 ? Theme.extraInk : .primary)
                figure("Fine", end, metrics.delayDays > 0 && entry.isActive ? SiteHealth.late.ink : .primary)
            }
        }
    }

    private var end: String {
        guard let planned = entry.record.plannedEnd else { return "da fissare" }
        guard entry.isActive, entry.metrics.delayDays > 0 else { return Day.short(planned) }
        return "\(Day.short(entry.metrics.forecastEnd)) (+\(entry.metrics.delayDays)g)"
    }

    private func figure(_ label: String, _ value: String, _ tone: Color = .primary) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label).font(.df(.caption)).foregroundStyle(.secondary)
            Text(value).font(.df(.callout).weight(.medium)).monospacedDigit().foregroundStyle(tone)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.85)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
