import SwiftUI

/// Il pannello di destra: Riepilogo · Sopralluogo · Assistente.
struct EditorInspector: View {
    let model: QuoteEditorModel
    let ui: EditorUI
    let focus: EditorFocus
    @Binding var tab: InspectorTab

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// La pagina nuova entra dal lato del tasto premuto.
    @State private var goesForward = true

    var body: some View {
        ZStack {
            Group {
                switch tab {
                case .summary: SummaryPanel(model: model, focus: focus)
                case .survey: SurveyPanel(model: model)
                case .assistant: AssistantPanel(model: model)
                }
            }
            .transition(reduceMotion ? .opacity : .asymmetric(
                insertion: .opacity.combined(with: .offset(x: goesForward ? 28 : -28)),
                removal: .opacity.combined(with: .offset(x: goesForward ? -28 : 28))))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
        .safeAreaBar(edge: .top, spacing: 0) {
            PanelTabs(tab: tab) { new in
                goesForward = new.index > tab.index
                withAnimation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion)) { tab = new }
            }
            .padding(.horizontal, 14)
            .padding(.top, 8)
            .padding(.bottom, 10)
        }
    }
}

/// I tre tasti in vetro che scambiano le pagine del pannello: la pastiglia
/// scivola sul tasto scelto. Da tastiera ⌥⌘1, ⌥⌘2, ⌥⌘3.
private struct PanelTabs: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme
    @Namespace private var glass
    let tab: InspectorTab
    let select: (InspectorTab) -> Void
    @State private var hovered: InspectorTab?

    var body: some View {
        HStack(spacing: 0) {
            ForEach(InspectorTab.allCases) { item in button(item) }
        }
        .padding(3)
        .glassEffect(.regular.interactive(), in: .capsule)
        .animation(Motion.resolve(Motion.snappy, reduceMotion: reduceMotion), value: tab)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Pagine del pannello")
    }

    private func button(_ item: InspectorTab) -> some View {
        let isOn = item == tab
        return Button { if !isOn { select(item) } } label: {
            Text(item.title)
                .font(.system(size: 13, weight: isOn ? .semibold : .regular))
                .lineLimit(1)
                // Al buio il blu sul blu si legge male: testo bianco su una pillola più accesa.
                .foregroundStyle(isOn && scheme == .light ? Color.accentColor : .primary)
                .frame(maxWidth: .infinity)
                .frame(height: 24)
                .background {
                    if isOn {
                        Capsule().fill(Color.accentColor.opacity(scheme == .light ? 0.16 : 0.55)).matchedGeometryEffect(id: "scelto", in: glass)
                    } else if hovered == item {
                        Capsule().fill(.primary.opacity(0.06))
                    }
                }
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 ? item : hovered == item ? nil : hovered }
        .help("\(item.title) (⌥⌘\(item.index + 1))")
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

private struct PanelTitle: View {
    let text: String
    var body: some View { Text(text).font(.df(.headline)).accessibilityAddTraits(.isHeader) }
}

// MARK: - Riepilogo

private struct SummaryPanel: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let model: QuoteEditorModel
    let focus: EditorFocus

    private var quote: EditorQuote { model.quote }
    private var totals: EditorTotals { quote.totals }
    private var main: [EditorSection] { quote.sections.filter { !$0.isOptional } }
    private var optional: [EditorSection] { quote.sections.filter(\.isOptional) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                sections
                Hairline()
                row("Subtotale", totals.subtotal)
                discount
                if totals.discountAmount > 0 { row("Imponibile", totals.taxable).transition(.opacity) }
                vat
                Hairline()
                total
                Hairline()
                payment
            }
            .font(.df(.callout))
            .padding(.horizontal, 16)
            .padding(.top, 6)
            .padding(.bottom, 24)
            .animation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion), value: quote.discountType)
            .animation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion), value: quote.sections.map(\.id))
        }
        .scrollEdgeEffectStyle(.soft, for: .top)
    }

    @ViewBuilder
    private var sections: some View {
        if quote.sections.isEmpty {
            Text("Nessuna sezione.").foregroundStyle(.secondary)
        }
        VStack(spacing: 8) {
            ForEach(main) { section in
                sectionRow(section) { Text(section.title) }
            }
        }
        if !optional.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text("Sezioni opzionali")
                    .font(.df(.footnote).weight(.semibold))
                    .foregroundStyle(.purple)
                ForEach(optional) { section in
                    Toggle(isOn: Binding(get: { section.isOptionalIncluded }, set: { value in
                        model.updateSection(section.id, "Includi nel totale") { $0.isOptionalIncluded = value }
                    })) {
                        sectionRow(section) { Text(section.title) }
                            .foregroundStyle(section.isOptionalIncluded ? .primary : .secondary)
                    }
                    .toggleStyle(.checkbox)
                    .disabled(model.isReadOnly)
                }
            }
        }
    }

    private func sectionRow(_ section: EditorSection, @ViewBuilder title: () -> Text) -> some View {
        HStack(spacing: 7) {
            Text(section.code)
                .font(.system(size: 12.5, weight: .semibold, design: .monospaced))
                .foregroundStyle(section.isOptional ? Color.purple : Color.accentColor)
                .frame(minWidth: 11, alignment: .leading)
            title().lineLimit(1).truncationMode(.tail).foregroundStyle(section.isOptional ? .primary : .secondary)
            Spacer(minLength: 6)
            Money(section.total).fixedSize()
        }
        .help("\(section.code) · \(section.title)")
        .accessibilityElement(children: .combine)
    }

    private func row(_ title: String, _ value: Double) -> some View {
        HStack {
            Text(title).foregroundStyle(.secondary)
            Spacer()
            Money(value).fontWeight(.medium)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Sconto

    private var discount: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text("Sconto").foregroundStyle(.secondary)
                Spacer(minLength: 0)
                if quote.discountType != nil {
                    NumberField(label: "Valore dello sconto", value: model.binding(\.discountValue), field: .discount, focus: focus,
                                isReadOnly: model.isReadOnly, range: quote.discountType == .percent ? 0...100 : 0...9_999_999)
                        .frame(width: 76)
                        .transition(.opacity)
                }
                PanelMenu(text: discountLabel, isReadOnly: model.isReadOnly) {
                    Picker("Sconto generale", selection: Binding(get: { quote.discountType }, set: { type in
                        model.perform("Sconto generale") {
                            $0.discountType = type
                            $0.discountValue = 0
                        }
                    })) {
                        Text("Nessuno").tag(DiscountType?.none)
                        Text("Percentuale %").tag(DiscountType?.some(.percent))
                        Text("Importo fisso €").tag(DiscountType?.some(.fixed))
                    }
                }
            }
            if totals.discountAmount > 0 {
                HStack {
                    Text(quote.discountType == .percent ? "Sconto \(ItalianNumber.string(quote.discountValue))%" : "Sconto (importo fisso)")
                    Spacer()
                    Money(-totals.discountAmount).foregroundStyle(.red)
                }
                .font(.df(.footnote))
                .foregroundStyle(.secondary)
                .transition(.opacity)
            }
        }
    }

    private var discountLabel: String {
        switch quote.discountType {
        case .percent: "%"
        case .fixed: "€"
        case nil: "Nessuno"
        }
    }

    // MARK: IVA e totale

    private var vat: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("IVA").foregroundStyle(.secondary)
                Spacer(minLength: 8)
                PanelMenu(text: QuoteOptions.vatLabel(quote.vatRate), isReadOnly: model.isReadOnly) {
                    Picker("Aliquota IVA", selection: Binding(get: { quote.vatRate }, set: { rate in
                        model.perform("IVA") { $0.vatRate = rate }
                    })) {
                        ForEach(QuoteOptions.vatRates, id: \.0) { Text($0.1).tag($0.0) }
                    }
                }
            }
            HStack {
                Text("IVA \(ItalianNumber.string(quote.vatRate))%")
                Spacer()
                Money(totals.vat)
            }
            .font(.df(.footnote))
            .foregroundStyle(.secondary)
        }
    }

    private var total: some View {
        HStack(alignment: .firstTextBaseline) {
            Text("Totale").font(.df(.headline))
            Spacer()
            Money(totals.total)
                .font(.df(size: 24, weight: .bold))
                .minimumScaleFactor(0.7)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Pagamento

    private var payment: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Condizioni di pagamento").font(.df(.footnote)).foregroundStyle(.secondary)
                Spacer(minLength: 0)
                if !model.isReadOnly {
                    Menu {
                        ForEach(QuoteOptions.paymentTerms, id: \.self) { terms in
                            Button(terms) { model.perform("Condizioni di pagamento") { $0.paymentTerms = terms } }
                        }
                    } label: { Label("Modelli", systemImage: "text.badge.plus") }
                        .menuStyle(.button)
                        .buttonStyle(RowIconButtonStyle())
                        .menuIndicator(.hidden)
                        .fixedSize()
                        .help("Scegli un modello")
                }
            }
            .frame(height: 26)
            InlineTextField(label: "Condizioni di pagamento", placeholder: "Condizioni di pagamento",
                            text: model.binding(\.paymentTerms), field: .paymentTerms, focus: focus, isReadOnly: model.isReadOnly,
                            multiline: true, returnBreaksLine: true, quiet: false, horizontal: 10, vertical: 8)
                .lineSpacing(2)
        }
    }
}

/// Tendina del pannello, nello stesso stile dei campi.
private struct PanelMenu<Items: View>: View {
    let text: String
    let isReadOnly: Bool
    @ViewBuilder let items: Items

    var body: some View {
        if isReadOnly {
            Text(text)
        } else {
            Menu {
                items.pickerStyle(.inline).labelsHidden()
            } label: {
                HStack(spacing: 5) {
                    Text(text).lineLimit(1)
                    Image(systemName: "chevron.up.chevron.down").font(.system(size: 9, weight: .semibold)).foregroundStyle(.secondary)
                }
                .modifier(FieldBox(isFocused: false, isReadOnly: false, quiet: false))
            }
            .menuStyle(.button)
            .buttonStyle(.plain)
            .menuIndicator(.hidden)
            .fixedSize()
        }
    }
}

// MARK: - Sopralluogo

/// Logistica, annotazioni e foto: si possono aggiungere anche a preventivo bloccato, come oggi.
private struct SurveyPanel: View {
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let model: QuoteEditorModel
    @State private var draft = ""

    private var quote: EditorQuote { model.head }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                Text(quote.status == .draft ? "Note e foto passano al cantiere quando il preventivo viene inviato."
                     : "Note e foto sono anche nella pagina del cantiere.")
                    .font(.df(.footnote))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                logistics
                notes
                photos
            }
            .padding(.horizontal, 16)
            .padding(.top, 6)
            .padding(.bottom, 24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollEdgeEffectStyle(.soft, for: .top)
    }

    private func animate(_ change: () -> Void) {
        withAnimation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion), change)
    }

    private var logistics: some View {
        VStack(alignment: .leading, spacing: 8) {
            PanelTitle(text: "Logistica di cantiere")
            ForEach(SiteLogistics.all) { level in
                LogisticsRow(level: level, isOn: quote.logistics == level.id) {
                    // Un secondo clic sulla scelta attuale la toglie, come oggi.
                    animate {
                        model.perform("Logistica di cantiere") { $0.logistics = $0.logistics == level.id ? nil : level.id }
                    }
                }
            }
        }
    }

    private var notes: some View {
        VStack(alignment: .leading, spacing: 8) {
            PanelTitle(text: "Annotazioni")
            TextField("Nuova annotazione", text: $draft,
                      prompt: Text("Es. contatore in cantina, chiavi dal vicino…"), axis: .vertical)
                .textFieldStyle(.plain)
                .labelsHidden()
                .lineLimit(2...8)
                .font(.df(.callout))
                .breaksLineOnShiftReturn()
                .modifier(FieldBox(isFocused: false, isReadOnly: false, quiet: false, horizontal: 10, vertical: 8))
                .onSubmit(add)
            HStack {
                Spacer()
                Button("Aggiungi annotazione", action: add)
                    .buttonStyle(.glass)
                    .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            if quote.survey.isEmpty {
                Text("Nessuna annotazione.").font(.df(.callout)).foregroundStyle(.secondary)
            }
            ForEach(quote.survey) { note in
                SurveyNoteRow(note: note) {
                    animate { model.perform("Elimina annotazione") { $0.survey.removeAll { $0.id == note.id } } }
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }

    private func add() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        animate {
            model.perform("Nuova annotazione") {
                $0.survey.insert(SurveyNote(id: UUID().uuidString, text: text,
                                            author: app.userName.components(separatedBy: " ").first ?? "", date: .now), at: 0)
            }
        }
        draft = ""
    }

    private var photos: some View {
        VStack(alignment: .leading, spacing: 8) {
            PanelTitle(text: "Foto")
            PhotoGrid(count: quote.surveyPhotos, columns: 3, isReadOnly: false) {
                model.perform("Aggiungi foto") { $0.surveyPhotos += 1 }
            } remove: {
                model.perform("Elimina foto") { $0.surveyPhotos -= 1 }
            }
        }
    }
}

private struct LogisticsRow: View {
    let level: SiteLogistics
    let isOn: Bool
    let action: () -> Void
    @State private var hovering = false

    /// Dal verde (semplice) al rosso (serve il suolo pubblico), come sul sito.
    private var tone: Color { [Color.green, .yellow, .orange, .red][level.id - 1] }

    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 9) {
                Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 16))
                    .foregroundStyle(isOn ? Color.accentColor : Color.secondary)
                    .contentTransition(.symbolEffect(.replace))
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 7) {
                        Text(level.title).font(.df(.callout).weight(.medium))
                        HStack(spacing: 2) {
                            ForEach(1...4, id: \.self) { step in
                                Capsule().fill(step <= level.id ? tone : Color.primary.opacity(0.12)).frame(width: 4, height: 10)
                            }
                        }
                    }
                    Text(level.detail)
                        .font(.df(.footnote))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(10)
            .background(isOn ? Color.accentColor.opacity(0.1) : .primary.opacity(hovering ? 0.07 : 0.04), in: .rect(cornerRadius: 10))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

private struct SurveyNoteRow: View {
    let note: SurveyNote
    let delete: () -> Void
    @State private var hovering = false

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text("\(note.author) · \(Format.date(note.date))").font(.df(.caption)).foregroundStyle(.secondary)
                Spacer(minLength: 0)
                Button(action: delete) { Label("Elimina annotazione", systemImage: "trash") }
                    .buttonStyle(RowIconButtonStyle())
                    .opacity(hovering ? 1 : 0)
            }
            .frame(height: 24)
            Text(note.text).font(.df(.callout)).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 11)
        .padding(.top, 5)
        .padding(.bottom, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.primary.opacity(0.04), in: .rect(cornerRadius: 10))
        .onHover { hovering = $0 }
        .contextMenu { Button("Elimina annotazione", systemImage: "trash", role: .destructive, action: delete) }
    }
}

// MARK: - Assistente

private enum AssistantStyle {
    /// Il viola che l'assistente ha già sul sito: quello di sistema in scuro vira al rosa.
    static let violet = Color(hex: 0x7C3AED)
}

/// La chat dell'assistente (finta nel prototipo: sul server `/api/ai/chat`).
/// Domande e risposte restano nel preventivo aperto anche cambiando linguetta.
private struct AssistantPanel: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let model: QuoteEditorModel
    @State private var draft = ""
    @FocusState private var focused: Bool

    private var canSend: Bool {
        !model.isAssistantThinking && !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if model.chat.isEmpty { welcome } else { conversation }
                    Color.clear.frame(height: 1).id("end")
                }
                .padding(.horizontal, 16)
                .padding(.top, 6)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollEdgeEffectStyle(.soft, for: .all)
            .onAppear { if !model.chat.isEmpty { proxy.scrollTo("end") } }
            .onChange(of: model.chat) {
                withAnimation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion)) { proxy.scrollTo("end", anchor: .bottom) }
            }
        }
        .safeAreaBar(edge: .bottom) { input }
        .task {
            // Aperta la linguetta si può scrivere subito, come oggi.
            try? await Task.sleep(for: .milliseconds(120))
            focused = true
        }
    }

    // MARK: Prima di cominciare

    private var welcome: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 10) {
                AssistantOrb(size: 34)
                Text("Assistente Edilizia").font(.df(.title3))
                Text("Conosco i tuoi preventivi passati e il listino. Chiedimi un prezzo, una quantità o come scrivere una voce.")
                    .font(.df(.callout))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, 6)
            VStack(alignment: .leading, spacing: 7) {
                Text("Domande frequenti").font(.df(.footnote)).foregroundStyle(.secondary)
                ForEach(AssistantSamples.questions, id: \.self) { question in
                    QuestionButton(text: question) { send(question) }
                }
            }
        }
        .transition(.opacity)
    }

    // MARK: Conversazione

    @ViewBuilder
    private var conversation: some View {
        HStack {
            Text("Assistente Edilizia").font(.df(.footnote)).foregroundStyle(.secondary)
            Spacer()
            Button { startOver() } label: { Label("Nuova conversazione", systemImage: "square.and.pencil") }
                .buttonStyle(RowIconButtonStyle())
                .help("Nuova conversazione")
                .disabled(model.isAssistantThinking)
        }
        .padding(.bottom, -8)
        ForEach(model.chat) { message in
            Group {
                if message.isUser { UserMessage(text: message.text) } else { AssistantMessage(text: message.text) }
            }
            .transition(.opacity.combined(with: .offset(y: 8)))
        }
        if model.isAssistantThinking {
            HStack(spacing: 8) {
                AssistantOrb(size: 18)
                Text("Cerco nei tuoi preventivi…").font(.df(.callout)).foregroundStyle(.secondary)
            }
            .transition(.opacity)
            .accessibilityElement(children: .combine)
        }
    }

    private var input: some View {
        HStack(alignment: .bottom, spacing: 6) {
            TextField("Messaggio per l'assistente", text: $draft, prompt: Text("Chiedi qualcosa sull'edilizia"), axis: .vertical)
                .textFieldStyle(.plain)
                .labelsHidden()
                .lineLimit(1...6)
                .font(.df(.callout))
                .focused($focused)
                .breaksLineOnShiftReturn()
                .onSubmit { send(draft) }
                .padding(.vertical, 6)
            Button { send(draft) } label: {
                Image(systemName: "arrow.up")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(canSend ? Color.white : .secondary)
                    .frame(width: 28, height: 28)
                    .background(canSend ? AnyShapeStyle(AssistantStyle.violet) : AnyShapeStyle(.primary.opacity(0.08)), in: .circle)
            }
            .buttonStyle(.plain)
            .disabled(!canSend)
            .help("Invia (Invio)")
            .accessibilityLabel("Invia")
            .animation(Motion.resolve(Motion.snappy, reduceMotion: reduceMotion), value: canSend)
        }
        .padding(.leading, 14)
        .padding(.trailing, 5)
        .padding(.vertical, 5)
        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 19))
        .padding(12)
        .contentShape(.rect)
        .onTapGesture { focused = true }
    }

    private func send(_ text: String) {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !model.isAssistantThinking else { return }
        draft = ""
        focused = true
        withAnimation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion)) { model.ask(text) }
    }

    private func startOver() {
        withAnimation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion)) { model.chat = [] }
        focused = true
    }
}

private struct QuestionButton: View {
    let text: String
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Text(text)
                    .font(.df(.callout))
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Image(systemName: "arrow.up")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(hovering ? Color.purple : .secondary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(hovering ? Color.purple.opacity(0.12) : .primary.opacity(0.055), in: .rect(cornerRadius: 11))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}

private struct UserMessage: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.df(.callout))
            .textSelection(.enabled)
            .foregroundStyle(.white)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(AssistantStyle.violet, in: .rect(cornerRadius: 16))
            .padding(.leading, 28)
            .frame(maxWidth: .infinity, alignment: .trailing)
    }
}

/// La risposta usa tutta la larghezza: in un pannello stretto si legge meglio
/// che dentro una nuvoletta. Grassetti ed elenchi si vedono formattati.
private struct AssistantMessage: View {
    let text: String
    @State private var hovering = false
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 7) {
                AssistantOrb(size: 18)
                Text("Assistente").font(.df(.footnote).weight(.semibold))
                Spacer(minLength: 0)
                Button(action: copy) {
                    Label("Copia la risposta", systemImage: copied ? "checkmark" : "doc.on.doc")
                        .contentTransition(.symbolEffect(.replace))
                }
                .buttonStyle(RowIconButtonStyle())
                .help("Copia la risposta")
                .opacity(hovering || copied ? 1 : 0)
            }
            .frame(height: 22)
            VStack(alignment: .leading, spacing: 6) {
                ForEach(Array(RichText.lines(text).enumerated()), id: \.offset) { _, line in
                    row(line)
                }
            }
            .font(.df(.callout))
            .lineSpacing(2)
            .textSelection(.enabled)
        }
        .contentShape(.rect)
        .onHover { hovering = $0 }
    }

    @ViewBuilder
    private func row(_ line: RichText.Line) -> some View {
        let content = Text(RichText.attributed(RichText.source([.init(spans: line.spans)])))
            .fixedSize(horizontal: false, vertical: true)
        switch line.kind {
        case .plain: content
        case .bullet: marked("•", content)
        case .ordered(let number): marked("\(number).", content)
        }
    }

    private func marked(_ mark: String, _ content: some View) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 7) {
            Text(mark).foregroundStyle(.secondary).monospacedDigit()
            content
        }
    }

    private func copy() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(RichText.plain(text), forType: .string)
        withAnimation(Motion.snappy) { copied = true }
        Task {
            try? await Task.sleep(for: .seconds(1.4))
            withAnimation(Motion.snappy) { copied = false }
        }
    }
}
