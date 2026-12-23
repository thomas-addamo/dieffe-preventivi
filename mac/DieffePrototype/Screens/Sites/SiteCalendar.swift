import Charts
import SwiftUI

/// Il calendario del cantiere: il mese con fasi ed eventi, l'elenco degli
/// eventi e, a destra, quanto costa un ritardo.
struct SiteCalendar: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let entry: SiteEntry
    let canEdit: Bool
    let width: CGFloat
    let editSettings: () -> Void

    @State private var month = 0
    @State private var draft: SiteEvent?
    @State private var deleteRequest: SiteEvent?

    var body: some View {
        SiteColumns(width: width, side: 0.36) {
            VStack(alignment: .leading, spacing: 26) {
                MonthGrid(entry: entry, month: month, canEdit: canEdit, open: { draft = $0 }, new: new, go: go)
                events
            }
        } trailing: {
            DelayAnalysis(entry: entry, canEdit: canEdit, editSettings: editSettings)
        }
        .onAppear {
            // Si apre su oggi, o sull'inizio dei lavori se devono ancora partire.
            let today = Day.today
            month = Self.firstDay(of: max(today, entry.record.start.map { $0 > today ? $0 : today } ?? today))
        }
        .sheet(item: $draft) { event in
            EventSheet(event: event, isNew: !entry.record.events.contains { $0.id == event.id }, save: save, delete: remove)
        }
        .alert("Eliminare «\(deleteRequest?.title ?? "")»?",
               isPresented: Binding { deleteRequest != nil } set: { if !$0 { deleteRequest = nil } }, presenting: deleteRequest) { event in
            Button("Elimina", role: .destructive) { remove(event) }
            Button("Annulla", role: .cancel) {}
        }
    }

    static func firstDay(of day: Int) -> Int { day - (Day.parts(day).day ?? 1) + 1 }

    /// −1 e +1 cambiano mese; 0 torna a oggi.
    private func go(_ step: Int) {
        let target = switch step {
        case 0: Self.firstDay(of: Day.today)
        case 1: Self.firstDay(of: month + 32)
        default: Self.firstDay(of: month - 1)
        }
        withAnimation(Motion.resolve(Motion.snappy, reduceMotion: reduceMotion)) { month = target }
    }

    private func new(_ day: Int) {
        draft = SiteEvent(id: UUID().uuidString, day: day, kind: .work, title: "")
    }

    private func save(_ event: SiteEvent) {
        withAnimation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion)) {
            model.store.updateSite(entry.id) { site in
                if let index = site.events.firstIndex(where: { $0.id == event.id }) { site.events[index] = event } else { site.events.append(event) }
            }
        }
    }

    private func remove(_ event: SiteEvent) {
        withAnimation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion)) {
            model.store.updateSite(entry.id) { $0.events.removeAll { $0.id == event.id } }
        }
    }

    private var events: some View {
        let all = entry.record.events.sorted { $0.day < $1.day }
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                PageHeading(text: "Eventi")
                Spacer()
                if canEdit {
                    Button("Nuovo evento", systemImage: "plus") { new(Day.today) }.buttonStyle(.glass).barControls()
                }
            }
            if all.isEmpty {
                Text("Nessun evento. Esempi: richiesta di occupazione del suolo pubblico, intervento dell'idraulico, consegna materiali.")
                    .font(.df(.callout))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                VStack(spacing: 0) {
                    ForEach(all) { event in
                        if event.id != all.first?.id { Divider().padding(.leading, 54).padding(.trailing, 10) }
                        EventRow(event: event, canEdit: canEdit, open: { draft = event }, delete: { deleteRequest = event })
                            .transition(.opacity)
                    }
                }
                .listCard()
            }
        }
    }
}

// MARK: - Mese

private struct MonthGrid: View {
    let entry: SiteEntry
    let month: Int
    let canEdit: Bool
    let open: (SiteEvent) -> Void
    let new: (Int) -> Void
    let go: (Int) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text(title)
                    .font(.df(.title3).weight(.semibold))
                    .contentTransition(.opacity)
                Spacer()
                Button("Oggi") { go(0) }.buttonStyle(.glass)
                HStack(spacing: 2) {
                    Button("Mese precedente", systemImage: "chevron.left") { go(-1) }.help("Mese precedente")
                    Button("Mese successivo", systemImage: "chevron.right") { go(1) }.help("Mese successivo")
                }
                .buttonStyle(RowIconButtonStyle())
            }
            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    ForEach(["lun", "mar", "mer", "gio", "ven", "sab", "dom"], id: \.self) { name in
                        Text(name)
                            .font(.df(.caption).weight(.medium))
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity)
                    }
                }
                .padding(.vertical, 6)
                ForEach(weeks, id: \.first) { week in
                    Rectangle().fill(Theme.hairline).frame(height: 0.5)
                    HStack(spacing: 0) {
                        ForEach(week, id: \.self) { day in
                            if day != week.first { Rectangle().fill(Theme.hairline).frame(width: 0.5) }
                            DayCell(day: day, isInMonth: Day.parts(day).month == Day.parts(month).month, isToday: day == Day.today,
                                    marks: marks(day), events: entry.record.events.filter { $0.covers(day) }, canEdit: canEdit, open: open, new: new)
                        }
                    }
                    .frame(height: 84)
                }
            }
            .background(Theme.cardFill, in: .rect(cornerRadius: Theme.cardRadius))
            .clipShape(.rect(cornerRadius: Theme.cardRadius))
            .overlay { RoundedRectangle(cornerRadius: Theme.cardRadius).strokeBorder(Theme.hairline, lineWidth: 0.5) }
            WrapLayout(spacing: 12, lineSpacing: 4) {
                ForEach(SiteEvent.Kind.allCases) { kind in
                    HStack(spacing: 5) {
                        RoundedRectangle(cornerRadius: 3).fill(kind.color).frame(width: 9, height: 9)
                        Text(kind.label)
                    }
                }
            }
            .font(.df(.caption))
            .foregroundStyle(.secondary)
        }
    }

    private var title: String {
        let text = Day.date(month).formatted(.dateTime.month(.wide).year().locale(Locale(identifier: "it_IT")))
        return text.prefix(1).uppercased() + text.dropFirst()
    }

    private var weeks: [[Int]] {
        let start = month - Day.weekday(month)
        let last = SiteCalendar.firstDay(of: month + 32) - 1
        return stride(from: start, through: last, by: 7).map { Array($0..<($0 + 7)) }
    }

    /// Inizio, fine prevista e stimata, e la fase di quel giorno (nei giorni lavorativi).
    private func marks(_ day: Int) -> [DayCell.Mark] {
        let site = entry.record
        var marks: [DayCell.Mark] = []
        if day == site.start { marks.append(.init(text: "Inizio", color: SiteHealth.notStarted)) }
        if day == site.plannedEnd { marks.append(.init(text: "Fine prevista", color: .done)) }
        if entry.isActive, entry.metrics.delayDays > 0, day == entry.metrics.forecastEnd { marks.append(.init(text: "Fine stimata", color: .late)) }
        if Day.isWorkday(day), let phase = site.phases.first(where: { phase in phase.start.map { $0 <= day && day <= phase.end ?? $0 } == true }) {
            marks.append(.init(text: phase.title, color: phase.doneOn == nil ? nil : .onTrack))
        }
        return marks
    }
}

private struct DayCell: View {
    struct Mark: Hashable {
        let text: String
        let color: SiteHealth?
    }

    let day: Int
    let isInMonth: Bool
    let isToday: Bool
    let marks: [Mark]
    let events: [SiteEvent]
    let canEdit: Bool
    let open: (SiteEvent) -> Void
    let new: (Int) -> Void
    @State private var hovering = false

    var body: some View {
        // Tre righe al massimo: prima gli eventi, che sono appuntamenti.
        let shownEvents = events.prefix(marks.isEmpty ? 3 : 2)
        let shownMarks = marks.prefix(3 - shownEvents.count)
        let hidden = events.count - shownEvents.count
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 0) {
                Text("\(Day.parts(day).day ?? 0)")
                    .font(.system(size: 12, weight: isToday ? .bold : .regular))
                    .monospacedDigit()
                    .foregroundStyle(isToday ? AnyShapeStyle(.white) : Day.isWorkday(day) ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary))
                    .frame(width: 20, height: 20)
                    .background { if isToday { Circle().fill(Color.accentColor) } }
                Spacer(minLength: 0)
                if hidden > 0 { Text("+\(hidden)").font(.system(size: 11)).foregroundStyle(.secondary) }
            }
            ForEach(shownMarks, id: \.self) { mark in
                pill(mark.text, ink: mark.color?.ink ?? .secondary, fill: (mark.color?.color ?? .gray).opacity(0.13))
            }
            ForEach(shownEvents) { event in
                Button { open(event) } label: { pill(event.title, ink: .white, fill: event.kind.color) }
                    .buttonStyle(.plain)
                    .disabled(!canEdit)
                    .help("\(event.kind.label): \(event.title)")
            }
            Spacer(minLength: 0)
        }
        .padding(4)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .opacity(isInMonth ? 1 : 0.4)
        .background(.primary.opacity(hovering && canEdit ? 0.04 : Day.isWorkday(day) ? 0 : 0.018))
        .contentShape(.rect)
        .onTapGesture { if canEdit { new(day) } }
        .onHover { hovering = $0 }
        .help(canEdit && events.isEmpty && marks.isEmpty ? "Nuovo evento il \(Day.short(day))" : "")
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Day.long(day))
        .accessibilityAction(named: "Nuovo evento") { if canEdit { new(day) } }
    }

    private func pill(_ text: String, ink: Color, fill: Color) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .medium))
            .lineLimit(1)
            .foregroundStyle(ink)
            .padding(.horizontal, 5)
            .frame(maxWidth: .infinity, minHeight: 16, alignment: .leading)
            .background(fill, in: .rect(cornerRadius: 5))
            .contentShape(.rect)
    }
}

// MARK: - Eventi

private struct EventRow: View {
    let event: SiteEvent
    let canEdit: Bool
    let open: () -> Void
    let delete: () -> Void
    @State private var hovering = false

    var body: some View {
        RowShell(isSelected: false) {
            HStack(spacing: 12) {
                Image(systemName: event.kind.symbol)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 32, height: 32)
                    .background(event.kind.color.gradient, in: .rect(cornerRadius: 9))
                VStack(alignment: .leading, spacing: 2) {
                    Text(event.title).font(.df(.body).weight(.medium))
                    Text(detail).font(.df(.footnote)).foregroundStyle(.secondary)
                }
                .lineLimit(1)
                Spacer(minLength: 0)
                if canEdit {
                    Button("Elimina evento", systemImage: "trash", action: delete)
                        .buttonStyle(RowIconButtonStyle())
                        .opacity(hovering ? 1 : 0)
                        .help("Elimina evento")
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 7)
            .opacity(event.lastDay < Day.today ? 0.6 : 1)
        }
        .onTapGesture { if canEdit { open() } }
        .onHover { hovering = $0 }
        .contextMenu {
            if canEdit {
                Button("Modifica…", systemImage: "pencil", action: open)
                Button("Elimina…", systemImage: "trash", role: .destructive, action: delete)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAction { if canEdit { open() } }
    }

    private var detail: String {
        [Day.short(event.day) + (event.endDay.map { " → \(Day.short($0))" } ?? ""), event.kind.label, event.notes]
            .compactMap(\.self).joined(separator: " · ")
    }
}

private struct EventSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State var event: SiteEvent
    let isNew: Bool
    let save: (SiteEvent) -> Void
    let delete: (SiteEvent) -> Void
    @State private var tried = false

    private var title: String { event.title.trimmingCharacters(in: .whitespaces) }

    var body: some View {
        SheetFrame(title: isNew ? "Nuovo evento" : "Modifica evento", action: "Salva", submit: submit) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                ForEach(SiteEvent.Kind.allCases) { kind in kindButton(kind) }
            }
            SheetField(title: "Titolo", text: $event.title, prompt: prompt, error: tried && title.isEmpty ? "Scrivi un titolo" : nil, takesFocus: true)
            HStack(alignment: .top, spacing: 14) {
                SheetDate(title: "Dal", day: Binding { event.day } set: { event.day = $0 ?? event.day }, proposed: event.day, canClear: false)
                SheetDate(title: "Al (facoltativo)", day: $event.endDay, from: event.day, proposed: event.day + 1, empty: "Più giorni…")
            }
            SheetField(title: "Note", text: Binding { event.notes ?? "" } set: { event.notes = $0.isEmpty ? nil : $0 },
                       prompt: "Protocollo, ditta, contatto…", lines: 2...5)
        } extra: {
            if !isNew {
                Button("Elimina", role: .destructive) {
                    dismiss()
                    delete(event)
                }
                .buttonStyle(.glass)
                .foregroundStyle(.red)
            }
        }
        .frame(width: 500)
        .onChange(of: event.day) { _, day in if let end = event.endDay, end < day { event.endDay = day } }
    }

    private var prompt: String {
        switch event.kind {
        case .publicSpace: "Richiesta occupazione suolo pubblico"
        case .work: "Interviene l'idraulico"
        default: "Titolo"
        }
    }

    private func kindButton(_ kind: SiteEvent.Kind) -> some View {
        let isOn = event.kind == kind
        return Button { withAnimation(Motion.snappy) { event.kind = kind } } label: {
            VStack(spacing: 5) {
                Image(systemName: kind.symbol).font(.system(size: 15, weight: .medium)).frame(height: 18)
                Text(kind.label).font(.df(.caption).weight(.medium)).lineLimit(1)
            }
            .foregroundStyle(isOn ? .white : .secondary)
            .frame(maxWidth: .infinity)
            .frame(height: 54)
            .background(isOn ? AnyShapeStyle(kind.color) : AnyShapeStyle(.primary.opacity(0.06)), in: .rect(cornerRadius: 12))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private func submit() {
        tried = true
        guard !title.isEmpty else { return }
        event.title = title
        if event.endDay == event.day { event.endDay = nil }
        save(event)
        dismiss()
    }
}

// MARK: - Tempi e costi

/// Quanto costa il ritardo, con la prova «e se sforassimo di…» e il grafico.
private struct DelayAnalysis: View {
    let entry: SiteEntry
    let canEdit: Bool
    let editSettings: () -> Void
    @State private var simulated: Double?

    private var site: SiteRecord { entry.record }
    private var metrics: SiteMetrics { entry.metrics }

    var body: some View {
        VStack(alignment: .leading, spacing: 26) {
            if site.start == nil || site.plannedEnd == nil || (site.dailyCost ?? 0) == 0 {
                missing
            } else {
                analysis
                if entry.archive == nil { simulation }
                chart
            }
        }
    }

    private var missing: some View {
        VStack(alignment: .leading, spacing: 10) {
            PageHeading(text: "Analisi tempi e costi")
            Text("Per calcolare quanto costa un ritardo servono la data di inizio, la fine prevista e il costo giornaliero del cantiere.")
                .font(.df(.callout))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if canEdit { Button("Imposta tempi e costi", action: editSettings).buttonStyle(.glassProminent).barControls() }
        }
    }

    private var analysis: some View {
        let isLate = metrics.delayDays > 0 && entry.isActive
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                PageHeading(text: "Analisi tempi e costi")
                Spacer()
                if canEdit { Button("Modifica", action: editSettings).buttonStyle(.link).font(.df(.callout)) }
            }
            VStack(spacing: 0) {
                row("Fine prevista", Day.short(site.plannedEnd))
                if entry.isActive {
                    row("Fine stimata", Day.short(metrics.forecastEnd), isLate ? .late : nil)
                    row("Ritardo stimato", isLate ? Day.count(metrics.delayDays) : "nessuno", isLate ? .late : .onTrack)
                    row("Costo del ritardo", Format.currency(metrics.delayCost), isLate ? .late : nil)
                }
                row("Costo al giorno", Format.currency(metrics.dailyBurn))
                row("Margine atteso", "\(Format.currency(metrics.margin)) (\(site.marginPercent.formatted(.number.locale(Format.numbers)))%)")
            }
            if let days = metrics.breakEvenDays, entry.archive == nil {
                Text("Oltre **\(Day.count(days))** di ritardo il cantiere va **in perdita**: ogni giorno in più costa \(Format.currency(metrics.dailyBurn))\(site.penaltyPerDay.map { $0 > 0 ? " (di cui \(Format.currency($0)) di penale)" : "" } ?? "").")
                    .font(.df(.callout))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func row(_ label: String, _ value: String, _ tone: SiteHealth? = nil) -> some View {
        VStack(spacing: 0) {
            HStack {
                Text(label).foregroundStyle(.secondary)
                Spacer(minLength: 8)
                Text(value).fontWeight(.semibold).monospacedDigit().foregroundStyle(tone?.ink ?? .primary)
            }
            .font(.df(.callout))
            .lineLimit(1)
            .padding(.vertical, 7)
            Divider()
        }
        .accessibilityElement(children: .combine)
    }

    private var simulation: some View {
        let days = simulated ?? Double(max(5, metrics.delayDays))
        let limit = Double(max(60, (metrics.breakEvenDays ?? 0) + 10, metrics.delayDays + 10))
        let cost = days * metrics.dailyBurn
        let margin = metrics.margin - cost
        let percent = metrics.contractNet > 0 ? margin / metrics.contractNet * 100 : 0
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                PageHeading(text: "E se sforassimo di…")
                Spacer()
                Text(Day.count(Int(days))).font(.df(.body).weight(.bold)).monospacedDigit()
            }
            Slider(value: Binding { days } set: { simulated = $0.rounded() }, in: 0...limit)
                .labelsHidden()
                .accessibilityLabel("Giorni di ritardo simulati")
                .accessibilityValue(Day.count(Int(days)))
            HStack(alignment: .top, spacing: 12) {
                result("Costo in più", Format.currency(cost), .late)
                result(margin >= 0 ? "Margine che resta" : "Perdita", Format.currency(abs(margin)), margin >= 0 ? .onTrack : .late,
                       detail: "\(percent.formatted(.number.precision(.fractionLength(1)).locale(Format.numbers)))%")
            }
        }
    }

    private func result(_ label: String, _ value: String, _ tone: SiteHealth, detail: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.df(.footnote)).foregroundStyle(.secondary)
            Text(value).font(.df(.body).weight(.bold)).foregroundStyle(tone.ink)
            if let detail { Text(detail).font(.df(.footnote)).foregroundStyle(.secondary) }
        }
        .monospacedDigit()
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Grafico

    private struct Point: Identifiable {
        let series: String
        let day: Int
        let value: Double
        var id: String { "\(series)-\(day)-\(value)" }
    }

    /// Due linee a gradini: dove si doveva essere e dove si è.
    private var points: [Point] {
        guard let start = site.start else { return [] }
        let hasWeights = site.phases.contains { $0.weight > 0 }
        let weight = { (phase: SitePhase) in hasWeights ? phase.weight : 1 }
        let total = max(1, site.phases.reduce(0) { $0 + weight($1) })
        var planned = [Point(series: "Programma", day: start, value: 0)], sum = 0.0
        for phase in site.phases where phase.end != nil {
            sum += weight(phase)
            planned.append(Point(series: "Programma", day: phase.end!, value: sum / total * 100))
        }
        var actual = [Point(series: "Reale", day: start, value: 0)]
        sum = 0
        for phase in site.phases.filter({ $0.doneOn != nil }).sorted(by: { $0.doneOn! < $1.doneOn! }) {
            sum += weight(phase)
            actual.append(Point(series: "Reale", day: max(start, phase.doneOn!), value: sum / total * 100))
        }
        if entry.isActive, let last = actual.last, last.day < Day.today { actual.append(Point(series: "Reale", day: Day.today, value: last.value)) }
        return planned + actual
    }

    @ViewBuilder
    private var chart: some View {
        let points = points
        if points.count > 3 {
            VStack(alignment: .leading, spacing: 10) {
                PageHeading(text: "Programma e reale")
                Chart {
                    ForEach(points) { point in
                        LineMark(x: .value("Giorno", Day.date(point.day)), y: .value("Avanzamento", point.value), series: .value("Linea", point.series))
                            .foregroundStyle(by: .value("Linea", point.series))
                            .lineStyle(StrokeStyle(lineWidth: point.series == "Reale" ? 2.5 : 1.5, dash: point.series == "Reale" ? [] : [5, 4]))
                            .interpolationMethod(.stepEnd)
                    }
                    if entry.isActive {
                        RuleMark(x: .value("Oggi", Day.date(Day.today)))
                            .foregroundStyle(.secondary.opacity(0.5))
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [2, 3]))
                            .annotation(position: .top, spacing: 2, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                                Text("oggi").font(.system(size: 11)).foregroundStyle(.secondary)
                            }
                    }
                }
                .chartForegroundStyleScale(["Programma": Color.gray, "Reale": Color.accentColor])
                .chartYScale(domain: 0...100)
                .chartYAxis {
                    AxisMarks(values: [0, 50, 100]) { value in
                        AxisGridLine()
                        AxisValueLabel { Text("\(value.as(Int.self) ?? 0)%") }
                    }
                }
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: 4)) { value in
                        AxisGridLine()
                        AxisValueLabel { if let date = value.as(Date.self) { Text(Day.short(Day.of(date))) } }
                    }
                }
                .chartLegend(position: .bottom, alignment: .leading)
                .frame(height: 210)
            }
        }
    }
}

// MARK: - Foglio «Tempi e costi»

struct SiteSettingsSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let site: SiteRecord
    @State private var name: String
    @State private var start: Int?
    @State private var end: Int?
    @State private var cost: String
    @State private var penalty: String
    @State private var margin: String

    init(site: SiteRecord) {
        self.site = site
        _name = State(initialValue: site.name)
        _start = State(initialValue: site.start)
        _end = State(initialValue: site.plannedEnd)
        _cost = State(initialValue: SheetNumber.text(site.dailyCost))
        _penalty = State(initialValue: SheetNumber.text(site.penaltyPerDay))
        _margin = State(initialValue: SheetNumber.text(site.marginPercent))
    }

    private var suggestedEnd: Int? { site.suggestedEnd(from: start) }
    private var isInverted: Bool { start.map { start in end.map { $0 < start } ?? false } ?? false }

    var body: some View {
        SheetFrame(title: "Tempi e costi del cantiere", subtitle: "Servono per il calendario e per calcolare quanto costa un eventuale ritardo.",
                   action: "Salva", submit: save) {
            SheetField(title: "Nome del cantiere", text: $name, takesFocus: true)
            HStack(alignment: .top, spacing: 14) {
                SheetDate(title: "Inizio lavori", day: $start, proposed: Day.nextWorkday(Day.today + 1))
                SheetDate(title: "Fine prevista", day: $end, from: start, proposed: suggestedEnd ?? (start ?? Day.today) + 14)
            }
            if let suggestedEnd, suggestedEnd != end {
                Button("Usa la fine calcolata dalle fasi: \(Day.short(suggestedEnd)) (\(site.workdays) giorni lavorativi)") { end = suggestedEnd }
                    .buttonStyle(.link)
                    .font(.df(.callout))
            }
            HStack(alignment: .top, spacing: 14) {
                SheetField(title: "Costo al giorno €", text: $cost, prompt: "es. 380",
                           hint: site.isDailyCostSuggested && cost == SheetNumber.text(site.dailyCost) ? "Proposto dall'IA" : nil)
                SheetField(title: "Penale al giorno €", text: $penalty, prompt: "0")
                SheetField(title: "Margine %", text: $margin, prompt: "20")
            }
            Text("Costo al giorno = squadra in cantiere + noli (ponteggio, attrezzature) + suolo pubblico. La penale è quella del contratto, se prevista.")
                .font(.df(.footnote))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        } extra: {}
        .frame(width: 540)
        .onChange(of: start) { _, _ in if isInverted { end = suggestedEnd ?? start } }
    }

    private func save() {
        model.store.updateSite(site.id) { record in
            let clean = name.trimmingCharacters(in: .whitespaces)
            if !clean.isEmpty { record.name = clean }
            record.start = start
            // Inizio senza fine: la propone il programma delle fasi.
            record.plannedEnd = end ?? suggestedEnd
            let newCost = SheetNumber.parse(cost)
            if newCost != record.dailyCost { record.isDailyCostSuggested = false }
            record.dailyCost = newCost
            record.penaltyPerDay = SheetNumber.parse(penalty)
            record.marginPercent = SheetNumber.parse(margin) ?? 20
        }
        dismiss()
    }
}
