import SwiftUI

/// Il diario del cantiere e, accanto, i consigli dell'IA con il meteo.
struct SiteNotes: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let entry: SiteEntry
    let canEdit: Bool
    let width: CGFloat
    @State private var text = ""
    @State private var editing: String?
    @State private var deleteRequest: SiteNote?
    @FocusState private var isWriting: Bool

    private var userName: String { model.userName.components(separatedBy: " ").first ?? "" }

    /// Le note del cantiere e quelle prese al sopralluogo, dalla più recente.
    private var notes: [SiteNote] {
        let survey = model.store.editor(for: entry.record.quoteID)?.head.survey ?? []
        return (entry.record.notes + survey.map { SiteNote(id: "survey-\($0.id)", text: $0.text, author: $0.author, date: $0.date, isFromSurvey: true) })
            .sorted { $0.date > $1.date }
    }

    var body: some View {
        SiteColumns(width: width, side: 0.38) {
            VStack(alignment: .leading, spacing: 16) {
                if canEdit { composer }
                list
            }
        } trailing: {
            SiteAdvicePanel(entry: entry, compact: false)
        }
        .alert("Eliminare questa nota?", isPresented: Binding { deleteRequest != nil } set: { if !$0 { deleteRequest = nil } },
               presenting: deleteRequest) { note in
            Button("Elimina", role: .destructive) { change { $0.notes.removeAll { $0.id == note.id } } }
            Button("Annulla", role: .cancel) {}
        }
    }

    private var isEmpty: Bool { text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    private var composer: some View {
        VStack(alignment: .trailing, spacing: 8) {
            TextField("Nuova nota", text: $text,
                      prompt: Text("Diario di cantiere: cosa è successo oggi, problemi, accordi con il cliente…"), axis: .vertical)
                .textFieldStyle(.plain)
                .labelsHidden()
                .lineLimit(3...10)
                .font(.df(.body))
                .focused($isWriting)
                // Invio va a capo, come in un diario; ⌘Invio aggiunge.
                .breaksLineOnShiftReturn(always: true)
                .modifier(FieldBox(isFocused: isWriting, isReadOnly: false, quiet: false, horizontal: 12, vertical: 10))
            Button("Aggiungi nota", action: add)
                .buttonStyle(.glassProminent)
                .barControls()
                .keyboardShortcut(.return, modifiers: .command)
                .disabled(isEmpty)
                .help("Aggiungi la nota (⌘Invio)")
        }
    }

    @ViewBuilder
    private var list: some View {
        let notes = notes
        if notes.isEmpty {
            Text("Nessuna nota nel diario.").font(.df(.callout)).foregroundStyle(.secondary)
        } else {
            VStack(spacing: 0) {
                ForEach(notes) { note in
                    if note.id != notes.first?.id { Divider().padding(.horizontal, 12) }
                    NoteRow(note: note, canEdit: canEdit && !note.isFromSurvey && (note.author == userName || model.isAdmin),
                            isEditing: editing == note.id, edit: { edit(note.id) }, save: { save(note, $0) }, delete: { deleteRequest = note })
                        .transition(.opacity)
                }
            }
            .listCard()
        }
    }

    private func change(_ edit: (inout SiteRecord) -> Void) {
        withAnimation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion)) { model.store.updateSite(entry.id, edit) }
    }

    private func add() {
        guard !isEmpty else { return }
        let body = text.trimmingCharacters(in: .whitespacesAndNewlines)
        change { $0.notes.append(SiteNote(id: UUID().uuidString, text: body, author: userName, date: .now)) }
        text = ""
    }

    private func edit(_ id: String?) {
        withAnimation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion)) { editing = id }
    }

    private func save(_ note: SiteNote, _ text: String) {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        change { site in
            guard !clean.isEmpty, clean != note.text, let index = site.notes.firstIndex(where: { $0.id == note.id }) else { return }
            site.notes[index].text = clean
            site.notes[index].isEdited = true
        }
        edit(nil)
    }
}

private struct NoteRow: View {
    let note: SiteNote
    let canEdit: Bool
    let isEditing: Bool
    let edit: () -> Void
    let save: (String) -> Void
    let delete: () -> Void
    @State private var hovering = false
    @State private var draft = ""
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 7) {
                Text(note.author).fontWeight(.semibold)
                Text(stamp).foregroundStyle(.secondary)
                if note.isFromSurvey { TagLabel(text: "Sopralluogo", color: SiteHealth.done.ink) }
                Spacer(minLength: 0)
                if canEdit, !isEditing {
                    HStack(spacing: 2) {
                        Button("Modifica nota", systemImage: "pencil", action: edit).help("Modifica")
                        Button("Elimina nota", systemImage: "trash", action: delete).help("Elimina")
                    }
                    .buttonStyle(RowIconButtonStyle())
                    .opacity(hovering ? 1 : 0)
                }
            }
            .font(.df(.footnote))
            .frame(height: 26)
            if isEditing {
                TextField("Nota", text: $draft, axis: .vertical)
                    .textFieldStyle(.plain)
                    .labelsHidden()
                    .lineLimit(2...12)
                    .focused($focused)
                    .breaksLineOnShiftReturn(always: true)
                    .modifier(FieldBox(isFocused: focused, isReadOnly: false, quiet: false, horizontal: 10, vertical: 8))
                    .onExitCommand { save(note.text) }
                HStack(spacing: 8) {
                    Spacer()
                    Button("Annulla") { save(note.text) }.buttonStyle(.glass)
                    Button("Salva") { save(draft) }.buttonStyle(.glassProminent).keyboardShortcut(.return, modifiers: .command)
                }
                .font(.df(.callout))
            } else {
                Text(note.text).fixedSize(horizontal: false, vertical: true)
            }
        }
        .font(.df(.body))
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.leading, 12)
        .padding(.trailing, 8)
        .padding(.top, 6)
        .padding(.bottom, 12)
        .contentShape(.rect)
        .calmHover($hovering)
        .animation(Motion.snappy, value: hovering)
        .onChange(of: isEditing) { _, now in
            guard now else { return }
            draft = note.text
            focused = true
        }
    }

    private var stamp: String {
        note.date.formatted(.dateTime.day().month(.abbreviated).hour().minute().locale(Locale(identifier: "it_IT")))
            + (note.isEdited ? " · modificata" : "")
    }
}

/// «Consigli per questo cantiere»: i primi due accanto alle fasi, tutti (e il
/// meteo, se ci sono lavori all'aperto) nella linguetta delle note.
struct SiteAdvicePanel: View {
    let entry: SiteEntry
    let compact: Bool
    var showAll: (() -> Void)?
    @State private var refreshes = 0
    @State private var isThinking = false

    var body: some View {
        let tips = entry.archive == nil ? entry.record.advice : []
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                PageHeading(text: "Consigli per questo cantiere", symbol: "sparkles")
                Spacer(minLength: 4)
                if entry.isActive, !entry.record.phases.isEmpty {
                    Button("Rigenera", systemImage: "arrow.clockwise") {
                        refreshes += 1
                        isThinking = true
                    }
                    .buttonStyle(RowIconButtonStyle())
                    .symbolEffect(.rotate, options: .nonRepeating, value: refreshes)
                    .disabled(isThinking)
                    .help("Rigenera i consigli")
                }
            }
            if tips.isEmpty {
                Text(entry.isPending ? "I consigli arrivano quando il preventivo viene accettato." : "Nessun consiglio per ora.")
                    .font(.df(.callout))
                    .foregroundStyle(.secondary)
            }
            VStack(alignment: .leading, spacing: 14) {
                ForEach(compact ? Array(tips.prefix(2)) : tips) { AdviceText(advice: $0) }
            }
            .opacity(isThinking ? 0.45 : 1)
            if compact, tips.count > 2, let showAll {
                Button("Mostra tutti (\(tips.count))", action: showAll).buttonStyle(.link).font(.df(.callout))
            }
            if !compact, !entry.record.weather.isEmpty { weather }
        }
        .animation(Motion.smooth, value: isThinking)
        .task(id: refreshes) {
            guard refreshes > 0 else { return }
            await Account.reporting { try await DataStore.shared.renewAdvice(of: entry.id) }
            isThinking = false
        }
    }

    private var weather: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 4) {
                ForEach(entry.record.weather) { day in
                    let isWet = day.rain >= 2
                    VStack(spacing: 4) {
                        Text(Day.short(day.day)).font(.df(.caption)).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
                        Image(systemName: isWet ? "cloud.rain.fill" : "sun.max.fill")
                            .symbolRenderingMode(.multicolor)
                            .font(.system(size: 15))
                            .frame(height: 18)
                        Text("\(day.high)°").font(.df(.footnote).weight(.medium)).monospacedDigit()
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
                    .background(isWet ? Color.blue.opacity(0.13) : .primary.opacity(0.045), in: .rect(cornerRadius: 10))
                    .help(day.rain > 0 ? "Pioggia prevista: \(day.rain.formatted(.number.locale(Format.numbers))) mm" : "Niente pioggia")
                }
            }
            Text("Meteo mostrato perché ci sono lavorazioni all'aperto ancora da fare.")
                .font(.df(.footnote))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, 4)
    }
}
