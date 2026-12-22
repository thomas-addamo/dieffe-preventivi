import SwiftUI

/// SAL e fatture: raggiunto, fatturato, incassato. Le regole sono quelle di
/// oggi: incassare vuol dire anche fatturato e raggiunto, e viceversa.
struct SitePayments: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let entry: SiteEntry
    let canEdit: Bool
    @State private var showsNew = false
    @State private var deleteRequest: SiteMilestone?

    private var milestones: [SiteMilestone] { entry.record.milestones }

    var body: some View {
        let m = entry.metrics
        VStack(alignment: .leading, spacing: 16) {
            FigureStrip(items: [
                .init(label: "Totale SAL", value: Format.currency(m.milestonesTotal)),
                .init(label: "Da fatturare", value: Format.currency(m.toInvoice), tone: m.toInvoice > 0 ? Theme.extraInk : .primary),
                .init(label: "Fatturato", value: Format.currency(m.invoiced)),
                .init(label: "Da incassare", value: Format.currency(m.toCollect), tone: m.toCollect > 0 ? Theme.extraInk : .primary),
            ])
            if m.milestonesTotal > 0 {
                VStack(spacing: 6) {
                    ProgressLine(value: m.invoiced / m.milestonesTotal * 100)
                    HStack {
                        Text("Fatturato \(Int((m.invoiced / m.milestonesTotal * 100).rounded()))%")
                        Spacer()
                        Text("Incassato \(Int((m.paid / m.milestonesTotal * 100).rounded()))%")
                    }
                    .font(.df(.footnote))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                }
            }
            if let sum = wrongSum {
                Label("Le percentuali dei SAL sommano \(sum.formatted(.number.locale(Format.numbers)))% invece di 100%: controlla le condizioni di pagamento.",
                      systemImage: "exclamationmark.triangle")
                    .font(.df(.callout))
                    .foregroundStyle(Theme.extraInk)
            }
            list
            if canEdit {
                Button("Aggiungi SAL", systemImage: "plus") { showsNew = true }
                    .buttonStyle(.glass)
                    .barControls()
            }
        }
        .sheet(isPresented: $showsNew) { NewMilestoneSheet(entry: entry) }
        .alert("Eliminare il SAL «\(deleteRequest?.label ?? "")»?",
               isPresented: Binding { deleteRequest != nil } set: { if !$0 { deleteRequest = nil } }, presenting: deleteRequest) { item in
            Button("Elimina", role: .destructive) { change { $0.milestones.removeAll { $0.id == item.id } } }
            Button("Annulla", role: .cancel) {}
        }
    }

    /// Le percentuali del preventivo principale dovrebbero fare 100.
    private var wrongSum: Double? {
        let main = milestones.filter { $0.quoteID == entry.record.quoteID }
        guard !main.isEmpty, main.allSatisfy({ $0.amount == nil }) else { return nil }
        let sum = main.reduce(0) { $0 + ($1.percent ?? 0) }
        return abs(sum - 100) > 0.5 ? sum : nil
    }

    private var list: some View {
        VStack(spacing: 0) {
            if milestones.isEmpty {
                Text("Nessun SAL. L'IA li ricava dalle condizioni di pagamento del preventivo\(canEdit ? "; puoi aggiungerli anche a mano" : "").")
                    .font(.df(.callout))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 28)
            }
            ForEach(milestones) { item in
                if item.id != milestones.first?.id { Divider().padding(.leading, 46).padding(.trailing, 10) }
                MilestoneRow(item: item, value: entry.value(of: item), vat: entry.record.vatRate, trigger: trigger(item), extra: extraCode(item),
                             canEdit: canEdit, setReached: { reach(item, $0) }, setInvoiced: { invoice(item, $0) }, setPaid: { pay(item, $0) },
                             setNumber: { number in update(item) { $0.invoiceNumber = number } }, delete: { deleteRequest = item })
                    .transition(.opacity)
            }
        }
        .listCard()
    }

    private func trigger(_ item: SiteMilestone) -> String {
        switch item.trigger {
        case .accept: "All'accettazione"
        case .start: "A inizio lavori"
        case .end: "A fine lavori"
        case .manual: "Da segnare a mano"
        case .phase(let id): "A fine «\(entry.record.phases.first { $0.id == id }?.title ?? "fase")»"
        }
    }

    private func extraCode(_ item: SiteMilestone) -> String? {
        guard let quote = entry.quotes.first(where: { $0.id == item.quoteID }), quote.isExtra else { return nil }
        return quote.code.components(separatedBy: "-").last
    }

    // MARK: Azioni

    private func change(_ edit: (inout SiteRecord) -> Void) {
        withAnimation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion)) { model.store.updateSite(entry.id, edit) }
    }

    private func update(_ item: SiteMilestone, _ edit: (inout SiteMilestone) -> Void) {
        change { site in
            guard let index = site.milestones.firstIndex(where: { $0.id == item.id }) else { return }
            edit(&site.milestones[index])
        }
    }

    /// Un SAL «a fine fase» raggiunto completa la fase; annullarlo la riapre.
    private func setPhase(of item: SiteMilestone, done: Bool, in site: inout SiteRecord) {
        guard case .phase(let id) = item.trigger, let index = site.phases.firstIndex(where: { $0.id == id }) else { return }
        site.phases[index].doneOn = done ? site.phases[index].doneOn ?? Day.today : nil
    }

    private func reach(_ item: SiteMilestone, _ on: Bool) {
        change { site in
            setPhase(of: item, done: on, in: &site)
            if let index = site.milestones.firstIndex(where: { $0.id == item.id }) { site.milestones[index].reachedOn = on ? Day.today : nil }
        }
    }

    private func invoice(_ item: SiteMilestone, _ on: Bool) {
        change { site in
            if on { setPhase(of: item, done: true, in: &site) }
            guard let index = site.milestones.firstIndex(where: { $0.id == item.id }) else { return }
            site.milestones[index].invoicedOn = on ? Day.today : nil
            if on { site.milestones[index].reachedOn = item.reachedOn ?? Day.today } else { site.milestones[index].paidOn = nil }
        }
    }

    private func pay(_ item: SiteMilestone, _ on: Bool) {
        change { site in
            if on { setPhase(of: item, done: true, in: &site) }
            guard let index = site.milestones.firstIndex(where: { $0.id == item.id }) else { return }
            site.milestones[index].paidOn = on ? Day.today : nil
            guard on else { return }
            site.milestones[index].invoicedOn = item.invoicedOn ?? Day.today
            site.milestones[index].reachedOn = item.reachedOn ?? Day.today
        }
    }
}

private struct MilestoneRow: View {
    let item: SiteMilestone
    let value: Double
    let vat: Double
    let trigger: String
    let extra: String?
    let canEdit: Bool
    let setReached: (Bool) -> Void
    let setInvoiced: (Bool) -> Void
    let setPaid: (Bool) -> Void
    let setNumber: (String?) -> Void
    let delete: () -> Void
    @State private var hovering = false
    @State private var number = ""
    @FocusState private var editsNumber: Bool

    private var isReached: Bool { item.reachedOn != nil }
    private var isInvoiced: Bool { item.invoicedOn != nil }
    /// In archivio un campo vuoto non serve.
    private var showsNumber: Bool { isInvoiced && (canEdit || item.invoiceNumber != nil) }

    /// A mano e a fine fase si segnano qui; gli altri scattano da soli.
    private var canToggle: Bool {
        guard canEdit, !isInvoiced else { return false }
        switch item.trigger {
        case .manual, .phase: return true
        default: return false
        }
    }

    private var hint: String {
        if isInvoiced { return "Già fatturato: togli prima la spunta Fatturato" }
        guard canToggle else { return "Scatta da solo: \(trigger.prefix(1).lowercased() + trigger.dropFirst())" }
        if case .phase = item.trigger { return isReached ? "Annulla: riapre la fase" : "Segna raggiunto: completa la fase" }
        return isReached ? "Annulla raggiunto" : "Segna raggiunto"
    }

    var body: some View {
        HStack(spacing: 10) {
            Button { setReached(!isReached) } label: {
                Image(systemName: isReached ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 21))
                    .foregroundStyle(isReached ? AnyShapeStyle(SiteHealth.onTrack.color) : AnyShapeStyle(.tertiary))
                    .contentTransition(.symbolEffect(.replace))
                    .contentShape(.circle)
            }
            .buttonStyle(.plain)
            .allowsHitTesting(canToggle)
            .help(hint)
            .accessibilityLabel(hint)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 7) {
                    Text(item.label).font(.df(.body).weight(.medium)).lineLimit(1)
                    if let percent = item.percent, item.amount == nil {
                        Text("\(percent.formatted(.number.locale(Format.numbers)))%").font(.df(.callout)).foregroundStyle(.secondary).fixedSize()
                    }
                    if let extra { TagLabel(text: extra, color: Theme.extraInk) }
                }
                // Se in una riga non ci sta tutto, si va su due.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 4) {
                        Text("\(trigger) ·")
                        state
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(trigger)
                        HStack(spacing: 4) { state }
                    }
                }
                .lineLimit(1)
                .font(.df(.footnote))
                .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack(alignment: .trailing, spacing: 2) {
                Text(Format.currency(value)).font(.df(.body).weight(.semibold))
                Text("\(Format.currency(value * (1 + vat / 100))) con IVA").font(.df(.caption)).foregroundStyle(.secondary)
            }
            .monospacedDigit()
            .fixedSize()

            HStack(spacing: 6) {
                CheckCapsule(label: isReached && !isInvoiced ? "Da fatturare" : "Fatturato", isOn: isInvoiced,
                             needsAttention: isReached && !isInvoiced) { setInvoiced(!isInvoiced) }
                CheckCapsule(label: isInvoiced && item.paidOn == nil ? "Da incassare" : "Incassato", isOn: item.paidOn != nil,
                             needsAttention: isInvoiced && item.paidOn == nil) { setPaid(item.paidOn == nil) }
            }
            .disabled(!canEdit)
            .frame(width: 224, alignment: .leading)

            TextField("N° fattura", text: $number, prompt: Text("N° fattura"))
                .textFieldStyle(.plain)
                .labelsHidden()
                .font(.df(.footnote))
                .monospacedDigit()
                .focused($editsNumber)
                .disabled(!canEdit)
                .modifier(FieldBox(isFocused: editsNumber, isReadOnly: !canEdit, quiet: false, horizontal: 8, vertical: 5))
                .frame(width: 78)
                .opacity(showsNumber ? 1 : 0)
                .allowsHitTesting(showsNumber)
                .accessibilityHidden(!showsNumber)
                .onSubmit { editsNumber = false }

            if canEdit {
                Button("Elimina SAL", systemImage: "trash", action: delete)
                    .buttonStyle(RowIconButtonStyle())
                    .opacity(hovering ? 1 : 0)
                    .help("Elimina SAL")
            }
        }
        .padding(.leading, 10)
        .padding(.trailing, 6)
        .padding(.vertical, 10)
        .contentShape(.rect)
        .calmHover($hovering)
        .animation(Motion.snappy, value: hovering)
        .onAppear { number = item.invoiceNumber ?? "" }
        .onChange(of: item.invoiceNumber) { _, new in number = new ?? "" }
        .onChange(of: editsNumber) { _, now in
            let clean = number.trimmingCharacters(in: .whitespaces)
            if !now, clean != item.invoiceNumber ?? "" { setNumber(clean.isEmpty ? nil : clean) }
        }
    }

    @ViewBuilder
    private var state: some View {
        Text(isReached ? "raggiunto il \(Day.short(item.reachedOn))" : "non ancora raggiunto")
            .foregroundStyle(isReached ? AnyShapeStyle(SiteHealth.onTrack.ink) : AnyShapeStyle(.secondary))
            .fixedSize()
        if canToggle {
            Button(isReached ? "Annulla" : "Segna raggiunto") { setReached(!isReached) }
                .buttonStyle(.link)
                .foregroundStyle(Color.accentColor)
                .fixedSize()
                .padding(.leading, 4)
                .help(hint)
        }
    }
}

/// «Fatturato», «Incassato»: verde se fatto, arancio se tocca farlo ora.
private struct CheckCapsule: View {
    let label: String
    let isOn: Bool
    let needsAttention: Bool
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        let color: Color = isOn ? SiteHealth.onTrack.color : needsAttention ? .orange : .gray
        let ink: Color = isOn ? SiteHealth.onTrack.ink : needsAttention ? Theme.extraInk : .secondary
        Button(action: action) {
            HStack(spacing: 5) {
                if isOn {
                    Image(systemName: "checkmark").font(.system(size: 10, weight: .bold))
                } else {
                    Circle().fill(color.opacity(needsAttention ? 1 : 0.5)).frame(width: 7, height: 7)
                }
                Text(label)
            }
            .font(.df(.footnote).weight(.medium))
            .foregroundStyle(ink)
            .padding(.horizontal, 11)
            .frame(height: 27)
            .background(color.opacity((isOn || needsAttention ? 0.13 : 0.07) + (hovering ? 0.07 : 0)), in: .capsule)
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .animation(Motion.snappy, value: hovering)
        .fixedSize()
        .help(isOn ? "Clic per togliere la spunta" : "Clic per segnare")
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

private struct NewMilestoneSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let entry: SiteEntry
    @State private var label = ""
    @State private var percent = ""
    @State private var amount = ""
    @State private var trigger = SiteMilestone.Trigger.manual
    @State private var quoteID = ""
    @State private var tried = false

    var body: some View {
        SheetFrame(title: "Nuovo SAL", action: "Aggiungi", submit: submit) {
            SheetField(title: "Descrizione", text: $label, prompt: "Es. Fine impianti",
                       error: tried && cleanLabel.isEmpty ? "Scrivi una descrizione" : nil, takesFocus: true)
            HStack(alignment: .top, spacing: 14) {
                SheetField(title: "Percentuale", text: $percent, prompt: "%", error: tried && value == nil ? "Scrivi la percentuale o l'importo" : nil)
                    .disabled(!amount.isEmpty)
                SheetField(title: "Oppure importo", text: $amount, prompt: "€")
                    .disabled(!percent.isEmpty)
            }
            if entry.quotes.count > 1 {
                picker("Su quale preventivo", $quoteID) {
                    ForEach(entry.quotes) { Text("\($0.code) (\($0.isExtra ? "extra" : "principale"))").tag($0.id) }
                }
            }
            picker("Quando scatta", $trigger) {
                Text("Lo segno io quando è raggiunto").tag(SiteMilestone.Trigger.manual)
                Text("A fine lavori").tag(SiteMilestone.Trigger.end)
                if !entry.record.phases.isEmpty { Divider() }
                ForEach(entry.record.phases) { Text("A fine «\($0.title)»").tag(SiteMilestone.Trigger.phase($0.id)) }
            }
        } extra: {}
        .frame(width: 480)
        .onAppear { quoteID = entry.record.quoteID }
    }

    private func picker(_ title: String, _ selection: Binding<some Hashable>, @ViewBuilder _ options: () -> some View) -> some View {
        FieldGroup(title: title) {
            Picker(title, selection: selection, content: options)
                .labelsHidden()
                .pickerStyle(.menu)
                .buttonStyle(.glass)
                .barControls()
        }
    }

    private var cleanLabel: String { label.trimmingCharacters(in: .whitespaces) }

    private var value: (percent: Double?, amount: Double?)? {
        if let percent = SheetNumber.parse(percent.replacing("%", with: "")), percent > 0, percent <= 100 { return (percent, nil) }
        if let amount = SheetNumber.parse(amount.replacing("€", with: "")), amount > 0 { return (nil, amount) }
        return nil
    }

    private func submit() {
        tried = true
        guard !cleanLabel.isEmpty, let value else { return }
        model.store.updateSite(entry.id) {
            $0.milestones.append(SiteMilestone(id: UUID().uuidString, quoteID: quoteID, label: cleanLabel,
                                               percent: value.percent, amount: value.amount, trigger: trigger))
        }
        dismiss()
    }
}
