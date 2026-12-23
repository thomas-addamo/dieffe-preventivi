import SwiftUI

/// Le fasi dei lavori: si spuntano, si trascinano per cambiare l'ordine (le
/// date si rimettono in fila da sole) e fanno scattare i SAL collegati.
struct SitePhases: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let entry: SiteEntry
    let canEdit: Bool
    let allDone: () -> Void

    @State private var openDetails: String?
    @State private var deleteRequest: SitePhase?
    @State private var title = ""
    @State private var days = ""

    private var phases: [SitePhase] { entry.record.phases }

    var body: some View {
        let total = phases.reduce(0) { $0 + $1.weight }
        VStack(alignment: .leading, spacing: 12) {
            VStack(spacing: 0) {
                if phases.isEmpty {
                    Text(entry.isPending ? "Le fasi arrivano quando il preventivo sarà accettato."
                         : canEdit ? "Nessuna fase: aggiungine una qui sotto." : "Nessuna fase.")
                        .font(.df(.callout))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 28)
                }
                ForEach(phases) { phase in
                    PhaseRow(phase: phase, share: total > 0 ? phase.weight / total * 100 : 0, canEdit: canEdit,
                             isFirst: phase.id == phases.first?.id, isOpen: openDetails == phase.id,
                             toggle: { toggle(phase) }, details: { open(phase.id) },
                             save: { note, days, weight in save(phase, note, days, weight) },
                             delete: { deleteRequest = phase })
                        .transition(.opacity)
                }
                .reorderable()
            }
            .reorderContainer(for: SitePhase.self, isEnabled: canEdit && phases.count > 1) { move in
                change { site in
                    let moved = site.phases.filter { move.sources.contains($0.id) }
                    site.phases.removeAll { move.sources.contains($0.id) }
                    let index = switch move.destination.position {
                    case .before(let id): site.phases.firstIndex { $0.id == id } ?? site.phases.endIndex
                    default: site.phases.endIndex
                    }
                    site.phases.insert(contentsOf: moved, at: index)
                }
            }
            .listCard()
            if canEdit, !entry.isPending { newPhase }
        }
        .alert("Eliminare la fase «\(deleteRequest?.title ?? "")»?",
               isPresented: Binding { deleteRequest != nil } set: { if !$0 { deleteRequest = nil } }, presenting: deleteRequest) { phase in
            Button("Elimina", role: .destructive) { change { $0.phases.removeAll { $0.id == phase.id } } }
            Button("Annulla", role: .cancel) {}
        }
    }

    private var newPhase: some View {
        HStack(spacing: 8) {
            TextField("Nuova fase", text: $title, prompt: Text("Nuova fase (es. Demolizioni, Tetto)…"))
                .modifier(FieldBox(isFocused: false, isReadOnly: false, quiet: false, horizontal: 12, vertical: 8))
                .onSubmit(add)
            TextField("Giorni", text: $days, prompt: Text("Giorni"))
                .monospacedDigit()
                .modifier(FieldBox(isFocused: false, isReadOnly: false, quiet: false, horizontal: 10, vertical: 8))
                .frame(width: 78)
                .help("Durata in giorni lavorativi")
                .onSubmit(add)
            Button("Aggiungi", systemImage: "plus", action: add)
                .buttonStyle(.glass)
                .barControls()
                .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
        }
        .textFieldStyle(.plain)
        .labelsHidden()
        .font(.df(.callout))
    }

    private func change(_ edit: (inout SiteRecord) -> Void) {
        withAnimation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion)) { model.store.updateSite(entry.id, edit) }
    }

    private func toggle(_ phase: SitePhase) {
        let done = phase.doneOn == nil
        change { site in
            guard let index = site.phases.firstIndex(where: { $0.id == phase.id }) else { return }
            site.phases[index].doneOn = done ? Day.today : nil
        }
        // Finite tutte le fasi, come oggi si propone di concludere i lavori.
        if done, phases.allSatisfy({ $0.doneOn != nil || $0.id == phase.id }) {
            Task {
                try? await Task.sleep(for: .milliseconds(500))
                allDone()
            }
        }
    }

    private func open(_ id: String?) {
        withAnimation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion)) { openDetails = openDetails == id ? nil : id }
    }

    private func save(_ phase: SitePhase, _ note: String, _ days: String, _ weight: String) {
        change { site in
            guard let index = site.phases.firstIndex(where: { $0.id == phase.id }) else { return }
            let note = note.trimmingCharacters(in: .whitespacesAndNewlines)
            site.phases[index].note = note.isEmpty ? nil : note
            if let days = SheetNumber.parse(days), days >= 1, days <= 999 { site.phases[index].days = Int(days.rounded()) }
            if let weight = SheetNumber.parse(weight), weight >= 0 { site.phases[index].weight = weight }
        }
        open(nil)
    }

    private func add() {
        let name = title.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }
        let duration = SheetNumber.parse(days).flatMap { (1...999).contains($0) ? Int($0.rounded()) : nil }
        change { $0.phases.append(SitePhase(id: UUID().uuidString, title: name, weight: 0, days: duration, isManual: true)) }
        title = ""
        days = ""
    }
}

private struct PhaseRow: View {
    let phase: SitePhase
    let share: Double
    let canEdit: Bool
    let isFirst: Bool
    let isOpen: Bool
    let toggle: () -> Void
    let details: () -> Void
    let save: (String, String, String) -> Void
    let delete: () -> Void
    @State private var hovering = false

    private var isDone: Bool { phase.doneOn != nil }
    private var isLate: Bool { !isDone && phase.end.map { $0 < Day.today } == true }

    var body: some View {
        VStack(spacing: 0) {
            if !isFirst { Divider().padding(.leading, 46).padding(.trailing, 10) }
            HStack(alignment: .top, spacing: 12) {
                Button(action: toggle) {
                    Image(systemName: isDone ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 21, weight: .regular))
                        .foregroundStyle(isDone ? AnyShapeStyle(SiteHealth.onTrack.color) : AnyShapeStyle(.tertiary))
                        .contentTransition(.symbolEffect(.replace))
                        .contentShape(.circle)
                }
                .buttonStyle(.plain)
                .disabled(!canEdit)
                .help(isDone ? "Segna da fare" : "Segna completata")
                .accessibilityLabel(isDone ? "Segna da fare" : "Segna completata")

                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(phase.title)
                            .font(.df(.body).weight(.medium))
                            .strikethrough(isDone, color: .secondary)
                            .foregroundStyle(isDone ? .secondary : .primary)
                            .fixedSize(horizontal: false, vertical: true)
                        if phase.isManual { Text("aggiunta a mano").font(.df(.caption)).foregroundStyle(.tertiary) }
                        if isLate { TagLabel(text: "in ritardo", color: SiteHealth.late.ink) }
                    }
                    Text(summary)
                        .font(.df(.footnote))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    if isOpen {
                        PhaseDetails(phase: phase, cancel: details, save: save).padding(.top, 8)
                            .transition(.opacity)
                    } else if let note = phase.note {
                        Text(note)
                            .font(.df(.callout))
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, 2)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                if canEdit {
                    HStack(spacing: 2) {
                        Button("Nota e dettagli", systemImage: "text.bubble", action: details)
                            .buttonStyle(RowIconButtonStyle())
                            .help("Nota, durata e importo")
                        Button("Elimina fase", systemImage: "trash", action: delete)
                            .buttonStyle(RowIconButtonStyle())
                            .help("Elimina fase")
                        Image(systemName: "line.3.horizontal")
                            .font(.system(size: 13))
                            .foregroundStyle(.tertiary)
                            .frame(width: 24, height: 26)
                            .help("Trascina la riga per cambiare l'ordine")
                            .accessibilityHidden(true)
                    }
                    .opacity(hovering ? 1 : 0)
                }
            }
            .padding(.leading, 10)
            .padding(.trailing, 8)
            .padding(.vertical, 10)
        }
        .background(Theme.cardFill)
        .contentShape(.rect)
        .calmHover($hovering)
        .animation(Motion.snappy, value: hovering)
        .contextMenu {
            if canEdit {
                Button(isDone ? "Segna da fare" : "Segna completata", systemImage: isDone ? "circle" : "checkmark.circle", action: toggle)
                Button("Nota e dettagli", systemImage: "text.bubble", action: details)
                Divider()
                Button("Elimina…", systemImage: "trash", role: .destructive, action: delete)
            }
        }
    }

    private var summary: String {
        var parts = [phase.start == nil ? "Date da fissare" : "\(Day.short(phase.start)) → \(Day.short(phase.end))"]
        if let days = phase.days { parts.append("\(days) gg lav.") }
        if phase.weight > 0 { parts.append("\(Format.currency(phase.weight)) (\(Int(share.rounded()))%)") }
        if let done = phase.doneOn { parts.append("fatta il \(Day.short(done))") }
        return parts.joined(separator: " · ")
    }
}

private struct PhaseDetails: View {
    let phase: SitePhase
    let cancel: () -> Void
    let save: (String, String, String) -> Void
    @State private var note = ""
    @State private var days = ""
    @State private var weight = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            TextField("Nota", text: $note, prompt: Text("Nota sulla fase (es. ditta, materiali, problemi)…"), axis: .vertical)
                .lineLimit(2...6)
                .breaksLineOnShiftReturn()
                .modifier(FieldBox(isFocused: false, isReadOnly: false, quiet: false, horizontal: 10, vertical: 8))
            HStack(spacing: 8) {
                Text("Durata")
                number($days, width: 52)
                Text("gg").padding(.trailing, 8)
                Text("Peso")
                number($weight, width: 88)
                Text("€")
                Spacer(minLength: 8)
                Button("Annulla", action: cancel).buttonStyle(.glass)
                Button("Salva", action: submit).buttonStyle(.glassProminent)
            }
            .foregroundStyle(.secondary)
        }
        .textFieldStyle(.plain)
        .labelsHidden()
        .font(.df(.callout))
        .onSubmit(submit)
        .onExitCommand(perform: cancel)
        .onAppear {
            note = phase.note ?? ""
            days = phase.days.map(String.init) ?? ""
            weight = phase.weight > 0 ? SheetNumber.text(phase.weight) : ""
        }
    }

    private func submit() { save(note, days, weight) }

    private func number(_ text: Binding<String>, width: CGFloat) -> some View {
        TextField("", text: text)
            .multilineTextAlignment(.trailing)
            .monospacedDigit()
            .foregroundStyle(.primary)
            .modifier(FieldBox(isFocused: false, isReadOnly: false, quiet: false, horizontal: 8, vertical: 5))
            .frame(width: width)
    }
}
