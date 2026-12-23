import SwiftUI

/// Le linguette della pagina del cantiere, le stesse di oggi.
enum SiteTab: String, CaseIterable, Hashable {
    case progress, payments, calendar, notes, photos, documents

    var title: String {
        switch self {
        case .progress: "Avanzamento"
        case .payments: "SAL e fatture"
        case .calendar: "Calendario"
        case .notes: "Note e consigli"
        case .photos: "Foto"
        case .documents: "Documenti"
        }
    }
}

/// La pagina di un cantiere (PROGETTO.md §7.7), disposta come oggi.
///
///     Ristrutturazione completa…  ● In ritardo      (Indicazioni) (Tempi e costi) (Concludi lavori)
///     ⌖ Via Po 21 · Luca Moretti · ☎ · ✉
///     [P-2026-104 accettato 58.900 €] [E1 extra…]
///     Logistica ▮▮▯▯ Intermedia                                                  Cambia
///     Avanzamento │ Imponibile │ Da fatturare │ Fine lavori
///     ( Avanzamento | SAL e fatture | Calendario | Note e consigli | Foto | Documenti )
struct SiteScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let id: String

    @State private var width: CGFloat = 1100
    @State private var showsSettings = false
    @State private var showsLogistics = false
    @State private var asksToComplete = false
    @State private var asksToDelete = false
    @State private var toast: String?
    /// I dettagli non sono arrivati.
    @State private var failed = false
    /// La linguetta nuova entra dal lato di quella premuta.
    @State private var goesForward = true
    /// L'ultima versione vista: mentre la pagina esce dopo «Concludi» non resta vuota.
    @State private var lastSeen: SiteEntry?

    var body: some View {
        if let entry = model.store.siteEntry(id) ?? lastSeen {
            page(entry)
                .onAppear { lastSeen = entry }
                .task(id: id) { await load() }
        }
    }

    private func page(_ entry: SiteEntry) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header(entry).padding(.bottom, 16)
                notice(entry)
                logistics(entry).padding(.bottom, 14)
                if !entry.isPending { numbers(entry).padding(.bottom, 16) }
                GlassTabs(items: SiteTab.allCases, selection: model.siteTab, title: \.title, label: "Parti del cantiere",
                          needsAttention: { $0 == .payments && entry.metrics.toInvoice > 0 }, select: show)
                    .padding(.bottom, 18)
                ZStack(alignment: .top) {
                    if entry.record.remote?.isLoaded == false { waiting } else { content(entry)
                        .id(model.siteTab)
                        .transition(reduceMotion ? .opacity : .asymmetric(
                            insertion: .opacity.combined(with: .offset(x: goesForward ? 28 : -28)),
                            removal: .opacity.animation(.easeOut(duration: 0.1))))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
            }
            .padding(.horizontal, Theme.pageMargin)
            .padding(.top, 14)
            .padding(.bottom, 40)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            .pageEntrance()
        }
        .onScrollPhaseChange { _, phase in HoverGate.shared.isScrolling = phase != .idle }
        .scrollEdgeEffectStyle(.soft, for: .top)
        .background(Theme.pageFill)
        .toast($toast)
        .navigationTitle(entry.record.name)
        .toolbar(removing: .title)
        .toolbar {
            ToolbarItem(placement: .navigation) {
                Button("Cantieri", systemImage: "chevron.left") { model.select(.cantieri) }
                    .help("Torna ai cantieri")
            }
            // Senza titolo i comandi scivolerebbero a sinistra.
            ToolbarSpacer(.flexible)
            PageToolbar()
        }
        .sheet(isPresented: $showsSettings) { SiteSettingsSheet(site: entry.record) }
        .alert("Concludere i lavori?", isPresented: $asksToComplete) {
            Button("Concludi e archivia") { complete() }
            Button("Non ancora", role: .cancel) {}
        } message: {
            Text(completionMessage(entry))
        }
        .alert("Eliminare definitivamente il cantiere «\(entry.record.name)»?", isPresented: $asksToDelete) {
            Button("Elimina", role: .destructive) {
                model.select(.cantieri)
                model.store.deleteSite(id)
                model.sitesMessage = "Cantiere eliminato"
            }
            Button("Annulla", role: .cancel) {}
        } message: {
            Text("Fasi, SAL, calendario, diario e foto non si potranno recuperare. I preventivi restano.")
        }
    }

    /// Nell'elenco ci sono solo i numeri: fasi, SAL e il resto arrivano adesso.
    private func load() async {
        failed = false
        failed = await !model.store.loadSite(id)
    }

    private var waiting: some View {
        VStack(spacing: 14) {
            if failed {
                Text("Non riesco a caricare questo cantiere.").font(.df(.callout)).foregroundStyle(.secondary)
                Button("Riprova") { Task { await load() } }.buttonStyle(.glass)
            } else {
                ProgressView()
            }
        }
        .frame(maxWidth: .infinity, minHeight: 220)
        .transition(.opacity)
    }

    private func show(_ tab: SiteTab) {
        let all = SiteTab.allCases
        goesForward = all.firstIndex(of: tab)! > all.firstIndex(of: model.siteTab)!
        withAnimation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion)) { model.siteTab = tab }
    }

    @ViewBuilder
    private func content(_ entry: SiteEntry) -> some View {
        let canEdit = entry.archive == nil && !model.store.isReadOnly
        switch model.siteTab {
        case .progress:
            SiteColumns(width: width, side: 0.32) {
                SitePhases(entry: entry, canEdit: canEdit) { asksToComplete = true }
            } trailing: {
                VStack(alignment: .leading, spacing: 24) {
                    if entry.record.start == nil, entry.isActive { startReminder }
                    SiteAdvicePanel(entry: entry, compact: true) { show(.notes) }
                }
            }
        case .payments: SitePayments(entry: entry, canEdit: canEdit)
        case .calendar: SiteCalendar(entry: entry, canEdit: canEdit, width: width) { showsSettings = true }
        case .notes: SiteNotes(entry: entry, canEdit: canEdit, width: width)
        case .photos: SitePhotos(entry: entry, canEdit: canEdit, say: { toast = $0 })
        case .documents: SiteDocuments(entry: entry, canEdit: canEdit, say: { toast = $0 })
        }
    }

    // MARK: Intestazione

    private func header(_ entry: SiteEntry) -> some View {
        HStack(alignment: .top, spacing: 20) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 10) {
                    Text(entry.record.name)
                        .font(.dfSerif(size: 28))
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    HealthBadge(health: entry.metrics.health)
                }
                contacts(entry)
                WrapLayout(spacing: 6) {
                    ForEach(entry.quotes) { quote in quoteLink(quote) }
                }
                .padding(.top, 4)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            actions(entry)
        }
    }

    private func contacts(_ entry: SiteEntry) -> some View {
        WrapLayout(spacing: 14, lineSpacing: 5) {
            Label(entry.record.address ?? "Indirizzo mancante", systemImage: "mappin.and.ellipse")
            if let client = entry.client {
                Button { model.showClient(client.id) } label: { Label(client.name, systemImage: "person") }
                    .help("Mostra la scheda del cliente")
                if let phone = client.phone {
                    Button { ClientLinks.call(phone) } label: { Label(phone, systemImage: "phone") }.help("Chiama")
                }
                if let email = client.email {
                    Button { ClientLinks.email(email) } label: { Label("Email", systemImage: "envelope") }.help(email)
                }
            }
        }
        .labelStyle(ContactLabelStyle())
        .buttonStyle(.plain)
        .font(.df(.callout))
        .monospacedDigit()
        .foregroundStyle(.secondary)
    }

    private func quoteLink(_ quote: QuoteSummary) -> some View {
        Button { model.openQuote(quote.id) } label: {
            HStack(spacing: 6) {
                Text(quote.code).fontWeight(.medium)
                Text(quote.isExtra ? "extra" : quote.status.label.lowercased()).foregroundStyle(.secondary)
                Text(Format.currency(quote.total)).fontWeight(.semibold)
            }
            .font(.df(.footnote))
            .monospacedDigit()
            .foregroundStyle(quote.isExtra ? Theme.extraInk : .primary)
            .padding(.horizontal, 4)
        }
        .buttonStyle(.glass)
        .help("Apri «\(quote.title)»")
    }

    private func actions(_ entry: SiteEntry) -> some View {
        let compact = width < 1000
        return HStack(spacing: 8) {
            Button("Indicazioni", systemImage: "arrow.triangle.turn.up.right.diamond") { ClientLinks.directions(to: entry.record) }
                .buttonStyle(.glass)
                .disabled(entry.record.address == nil)
                .help("Indicazioni stradali in Mappe")
            if entry.archive == nil, !model.store.isReadOnly {
                Button("Tempi e costi", systemImage: "slider.horizontal.3") { showsSettings = true }
                    .buttonStyle(.glass)
                    .help("Nome, date, costo al giorno, penale e margine")
            }
            if entry.isActive {
                Button("Concludi lavori", systemImage: "flag.checkered") { asksToComplete = true }
                    .labelStyle(.titleAndIcon)
                    .buttonStyle(.glassProminent)
            }
        }
        .labelStyle(compact ? AnyLabelStyle(.iconOnly) : AnyLabelStyle(.titleAndIcon))
        .barControls()
        .fixedSize()
    }

    // MARK: Archivio e attesa

    @ViewBuilder
    private func notice(_ entry: SiteEntry) -> some View {
        if let archive = entry.archive {
            HStack(spacing: 14) {
                Image(systemName: "archivebox").font(.system(size: 18, weight: .medium)).foregroundStyle(SiteHealth.done.ink)
                Text(archiveText(archive))
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: 8) {
                    if case .completed = archive {
                        Button("Riapri cantiere", systemImage: "arrow.uturn.backward", action: reopen).buttonStyle(.glass)
                    }
                    if model.isAdmin {
                        Button("Elimina…", role: .destructive) { asksToDelete = true }
                            .buttonStyle(.glass)
                            .foregroundStyle(.red)
                            .help("Elimina definitivamente il cantiere")
                    }
                }
                .barControls()
                .fixedSize()
            }
            .font(.df(.callout))
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(SiteHealth.done.color.opacity(0.1), in: .rect(cornerRadius: Theme.cardRadius))
            .padding(.bottom, 14)
        } else if entry.isPending {
            Label("Il preventivo è stato inviato ma non ancora accettato: il cantiere è in attesa. Puoi già annotare sopralluoghi ed eventi; fasi e SAL arrivano all'accettazione.",
                  systemImage: "hourglass")
                .font(.df(.callout))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(.primary.opacity(0.045), in: .rect(cornerRadius: Theme.cardRadius))
                .padding(.bottom, 14)
        }
    }

    private func archiveText(_ archive: SiteEntry.Archive) -> String {
        switch archive {
        case .completed(let day): "Lavori conclusi il \(Day.long(day)): il cantiere è in archivio e si consulta in sola lettura."
        case .withdrawn: "In archivio perché il preventivo principale non è più inviato o accettato. Torna in corso da solo, con tutti i suoi dati, quando il preventivo torna inviato o accettato."
        }
    }

    private func completionMessage(_ entry: SiteEntry) -> String {
        let open = entry.record.milestones.filter { $0.invoicedOn == nil }
        let base = "Il cantiere va in archivio con fasi, SAL, calendario, diario e foto: si consulta quando serve e si può riaprire."
        guard !open.isEmpty else { return base }
        let value = Format.currency(open.reduce(0) { $0 + entry.value(of: $1) })
        return base + "\n\nAttenzione: \(open.count == 1 ? "1 SAL non è ancora fatturato" : "\(open.count) SAL non sono ancora fatturati") (\(value)). In archivio non arrivano più i promemoria."
    }

    private func complete() {
        model.store.updateSite(id) { $0.completedOn = Day.today }
        model.sitesMessage = "Lavori conclusi: il cantiere è in archivio e si può riaprire."
        model.select(.cantieri)
    }

    private func reopen() {
        withAnimation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion)) {
            model.store.updateSite(id) { $0.completedOn = nil }
            toast = "Cantiere riaperto"
        }
    }

    // MARK: Logistica

    /// Sta sul preventivo principale: la stessa del pannello Sopralluogo.
    private func logistics(_ entry: SiteEntry) -> some View {
        let level = SiteLogistics.all.first { $0.id == model.store.logistics(of: entry.record) }
        let canEdit = entry.archive == nil && !model.store.isReadOnly
        return HStack(spacing: 10) {
            Image(systemName: "truck.box").foregroundStyle(.secondary).accessibilityHidden(true)
            Text("Logistica").foregroundStyle(.secondary)
            if let level {
                LogisticsDots(level: level.id)
                Text(level.title).fontWeight(.semibold)
                Text(level.detail).foregroundStyle(.secondary).lineLimit(1).help(level.detail)
            } else {
                Text(canEdit ? "Da indicare dopo il sopralluogo" : "Non indicata").foregroundStyle(.tertiary)
            }
            Spacer(minLength: 0)
            if canEdit {
                Button(level == nil ? "Indica" : "Cambia") { showsLogistics = true }
                    .buttonStyle(.link)
                    .roundPopover(isPresented: $showsLogistics) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Logistica di cantiere").font(.df(.headline)).padding(.bottom, 2)
                            ForEach(SiteLogistics.all) { item in
                                LogisticsRow(level: item, isOn: item.id == level?.id) {
                                    // Un secondo clic sulla scelta attuale la toglie, come oggi.
                                    model.store.setLogistics(item.id == level?.id ? nil : item.id, of: entry.record)
                                }
                            }
                        }
                        .padding(16)
                        .frame(width: 380)
                    }
            }
        }
        .font(.df(.callout))
        .padding(.vertical, 9)
        .overlay(alignment: .top) { Divider() }
        .overlay(alignment: .bottom) { Divider() }
    }

    // MARK: Numeri

    private func numbers(_ entry: SiteEntry) -> some View {
        let site = entry.record, m = entry.metrics
        let isLate = m.delayDays > 0 && entry.isActive
        return FigureStrip(items: [
            .init(label: "Avanzamento", value: "\(Int(m.progress.rounded()))%",
                  detail: entry.archive != nil ? nil : m.expected.map { "Atteso oggi \(Int($0.rounded()))%" } ?? "Imposta l'inizio lavori per il confronto",
                  bar: .init(value: m.progress, expected: entry.isActive ? m.expected : nil, color: m.health.color)),
            .init(label: "Imponibile lavori", value: Format.currency(m.contractNet), detail: "\(Format.currency(m.contractGross)) con IVA"),
            .init(label: "Da fatturare", value: Format.currency(m.toInvoice), detail: "Fatturato \(Format.currency(m.invoiced))",
                  tone: m.toInvoice > 0 ? Theme.extraInk : .primary, action: { show(.payments) }),
            .init(label: "Fine lavori", value: site.plannedEnd == nil ? "Da fissare" : Day.short(isLate ? m.forecastEnd : site.plannedEnd),
                  detail: isLate ? "+\(Day.count(m.delayDays)) · costo \(Format.currency(m.delayCost))"
                      : site.start.map { "Inizio \(Day.short($0))" } ?? "Nessuna data di inizio",
                  tone: isLate ? SiteHealth.late.ink : .primary, action: { show(.calendar) }),
        ])
    }

    private var startReminder: some View {
        VStack(alignment: .leading, spacing: 8) {
            PageHeading(text: "Quando partono i lavori?", symbol: "calendar.badge.clock")
            Text("Con la data di inizio le fasi si distribuiscono nel calendario e si può misurare il ritardo.")
                .font(.df(.callout))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button("Imposta le date") { showsSettings = true }
                .buttonStyle(.glassProminent)
                .barControls()
        }
    }
}

private struct ContactLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 5) {
            configuration.icon.font(.system(size: 11.5))
            configuration.title.lineLimit(1)
        }
        .contentShape(.rect)
    }
}

/// Due colonne, o una sotto l'altra quando la finestra è stretta.
struct SiteColumns<Leading: View, Trailing: View>: View {
    let width: CGFloat
    /// Quanta larghezza prende la colonna di destra.
    let side: CGFloat
    @ViewBuilder var leading: Leading
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(alignment: .top, spacing: 28) {
            leading.frame(maxWidth: .infinity, alignment: .topLeading)
            trailing.frame(width: max(240, (width - 2 * Theme.pageMargin) * side), alignment: .topLeading)
        }
    }
}

/// Mette gli elementi in fila e va a capo quando non ci stanno.
struct WrapLayout: Layout {
    var spacing: CGFloat = 6
    /// Tra una riga e l'altra; se manca, come tra gli elementi.
    var lineSpacing: CGFloat?

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(subviews, width: proposal.width ?? .infinity).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (view, frame) in zip(subviews, arrange(subviews, width: bounds.width).frames) {
            view.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), proposal: ProposedViewSize(frame.size))
        }
    }

    private func arrange(_ subviews: Subviews, width: CGFloat) -> (frames: [CGRect], size: CGSize) {
        var frames: [CGRect] = [], x: CGFloat = 0, y: CGFloat = 0, line: CGFloat = 0, widest: CGFloat = 0
        for view in subviews {
            var size = view.sizeThatFits(.unspecified)
            size.width = min(size.width, width)
            if x > 0, x + size.width > width {
                x = 0
                y += line + (lineSpacing ?? spacing)
                line = 0
            }
            frames.append(CGRect(origin: CGPoint(x: x, y: y), size: size))
            x += size.width + spacing
            line = max(line, size.height)
            widest = max(widest, x - spacing)
        }
        return (frames, CGSize(width: widest, height: y + line))
    }
}
