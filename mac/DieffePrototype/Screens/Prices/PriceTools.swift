import SwiftUI

/// Riordino automatico: cosa ha fatto stanotte, cosa sta per eliminare, avvio a mano.
struct PriceTidyStrip: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let isTidying: Bool
    let tidy: () -> Void
    @State private var showsHelp = false
    @State private var showsRisk = false

    var body: some View {
        let risk = model.store.pricesAtRisk
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: "wand.and.sparkles")
                .font(.system(size: 17))
                .foregroundStyle(Color.accentColor)
                .symbolEffect(.variableColor.iterative, isActive: isTidying && !reduceMotion)
                .frame(width: 24)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 2) {
                    Text("Riordino automatico").font(.df(.callout).weight(.semibold))
                    Button("Come funziona", systemImage: "info.circle") { showsHelp = true }
                        .buttonStyle(RowIconButtonStyle())
                        .help("Come funziona")
                        .roundPopover(isPresented: $showsHelp) { help }
                }
                WrapLayout(spacing: 10, lineSpacing: 2) {
                    Text(status).foregroundStyle(.secondary).contentTransition(.opacity)
                    if model.store.priceReport?.hasDetails == true, !isTidying {
                        Button("Dettagli") { model.priceSheet = .report }.buttonStyle(.link)
                    }
                    // Resta finché l'elenco è aperto, anche se le hai fissate tutte.
                    if !risk.isEmpty || showsRisk {
                        Button(risk.isEmpty ? "Nessuna voce da eliminare" : "\(Format.count(risk.count, "voce", "voci")) da eliminare entro un mese") { showsRisk = true }
                            .buttonStyle(.plain)
                            .fontWeight(.medium)
                            .foregroundStyle(Theme.extraInk)
                            .help("Vedi quali, e fissa quelle da tenere")
                            .roundPopover(isPresented: $showsRisk) { AtRiskList() }
                    }
                }
                .font(.df(.callout))
            }
            Spacer(minLength: 8)
            HStack(spacing: 8) {
                if model.isAdmin {
                    Menu {
                        Picker("Elimina le voci non usate da", selection: retention) {
                            ForEach(DataStore.retentionOptions, id: \.self) { Text("\($0) mesi").tag($0) }
                        }
                        .pickerStyle(.inline)
                    } label: {
                        Text("Conserva \(model.store.priceRetention) mesi")
                    }
                    .menuStyle(.button)
                    .buttonStyle(.glass)
                    .fixedSize()
                    .help("Dopo quanto tempo senza uso una voce si elimina")
                }
                Button(action: tidy) {
                    HStack(spacing: 6) {
                        if isTidying { ProgressView().controlSize(.small) }
                        Text(isTidying ? "Riordino…" : "Riordina ora")
                    }
                }
                .buttonStyle(.glass)
                .disabled(isTidying)
                .fixedSize()
            }
            .barControls()
        }
        .padding(.vertical, 8)
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.hairline).frame(height: 0.5) }
    }

    private var status: String {
        if isTidying { return "Rileggo il catalogo e cerco i doppioni…" }
        guard let report = model.store.priceReport else { return "Il primo riordino avverrà questa notte." }
        return "Ultimo \(Format.ago(report.date)) · \(report.summary)"
    }

    private var retention: Binding<Int> {
        Binding { model.store.priceRetention } set: { months in
            guard model.store.allowsWriting() else { return }
            withAnimation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion)) {
                model.store.setPriceRetention(months)
                model.priceMessage = "Le voci non usate si eliminano dopo \(months) mesi"
            }
        }
    }

    private var help: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Ogni notte il listino si sistema da solo").font(.df(.headline))
            point("square.grid.2x2", "Mette ogni voce nella sua categoria e le dà il codice.")
            point("arrow.triangle.merge", "Unisce i doppioni: resta la voce più usata.")
            point("trash", "Elimina quelle che non usi da più di \(model.store.priceRetention) mesi.")
            point("pin", "Le voci fissate non le tocca mai.")
        }
        .padding(16)
        .frame(width: 340, alignment: .leading)
    }

    private func point(_ symbol: String, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: symbol).foregroundStyle(Color.accentColor).frame(width: 18).accessibilityHidden(true)
            Text(text).fixedSize(horizontal: false, vertical: true)
        }
        .font(.df(.callout))
    }
}

/// Le voci che stanno per essere eliminate: un tocco sulla puntina le salva.
private struct AtRiskList: View {
    @Environment(AppModel.self) private var model
    /// Quelle di quando si è aperta: una voce fissata resta qui, con la puntina piena.
    @State private var ids: [String] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Non le usi da quasi \(model.store.priceRetention) mesi").font(.df(.headline))
            Text("Fissa quelle che vuoi tenere.").font(.df(.callout)).foregroundStyle(.secondary).padding(.bottom, 6)
            ScrollView {
                VStack(spacing: 2) {
                    ForEach(ids.compactMap(model.store.price)) { item in
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(item.description).lineLimit(1).help(item.description)
                                Text(item.usage).font(.df(.footnote)).foregroundStyle(.secondary)
                            }
                            .font(.df(.callout))
                            Spacer(minLength: 8)
                            Button(item.isPinned ? "Fissata" : "Fissa", systemImage: item.isPinned ? "pin.fill" : "pin") {
                                withAnimation(Motion.snappy) { model.store.updatePrice(item.id) { $0.isPinned.toggle() } }
                            }
                            .buttonStyle(.glass)
                            .foregroundStyle(item.isPinned ? Color.accentColor : .primary)
                            .fixedSize()
                        }
                        .padding(.vertical, 5)
                    }
                }
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(maxHeight: 300)
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(width: 440, alignment: .leading)
        .onAppear { ids = model.store.pricesAtRisk.map(\.id) }
    }
}

// MARK: - Ricerca IA

/// Si scrive una lavorazione: l'IA guarda il listino e i prezzi già fatti nei preventivi.
struct PriceAskBar: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var focused: Bool

    var body: some View {
        @Bindable var model = model
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                AssistantOrb(size: 18)
                TextField("Chiedi all'IA", text: $model.priceQuestion,
                          prompt: Text("Chiedi all'IA quanto l'hai fatta pagare: cappotto termico, posa gres…"))
                    .textFieldStyle(.plain)
                    .labelsHidden()
                    .font(.df(.body))
                    .focused($focused)
                    .onSubmit(ask)
                    .onKeyPress(.escape) {
                        guard model.priceSearch != nil || !model.priceQuestion.isEmpty else { return .ignored }
                        close()
                        return .handled
                    }
                if model.isAskingPrices {
                    ProgressView().controlSize(.small)
                } else if model.priceSearch != nil {
                    Button("Chiudi", systemImage: "xmark.circle.fill", action: close)
                        .buttonStyle(RowIconButtonStyle())
                        .help("Chiudi i risultati")
                }
                Button("Cerca", action: ask)
                    .buttonStyle(.glass)
                    .disabled(question.isEmpty || model.isAskingPrices)
            }
            .padding(.leading, 14)
            .padding(.trailing, 6)
            .frame(height: 42)
            .glassEffect(.regular.interactive(), in: .capsule)
            .overlay { Capsule().strokeBorder(Color.accentColor, lineWidth: 1.5).opacity(focused ? 1 : 0) }
            .contentShape(.capsule)
            .onTapGesture { focused = true }
            .animation(Motion.snappy, value: focused)

            if let result = model.priceSearch {
                PriceAnswer(result: result).transition(.opacity)
            }
        }
        .onChange(of: model.priceTask, initial: true) { _, task in
            guard task == .ask else { return }
            model.priceTask = nil
            Task { focused = true }
        }
    }

    private var question: String { model.priceQuestion.trimmingCharacters(in: .whitespaces) }

    private func ask() {
        guard !question.isEmpty else { return }
        model.ask(question)
    }

    private func close() {
        withAnimation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion)) {
            model.priceSearch = nil
            model.priceQuestion = ""
        }
    }
}

extension AppModel {
    func ask(_ question: String) {
        guard !isAskingPrices else { return }
        priceQuestion = question
        isAskingPrices = true
        Task {
            var answer: PriceSearch?
            if store.isLive {
                await Account.reporting {
                    answer = PriceSearch(question, try await Assistant.search(question), prices: store.prices, quotes: store.quotes)
                }
            } else {
                try? await Task.sleep(for: .milliseconds(900))
                answer = PriceSearch(question, prices: store.prices) { self.quote($0)?.createdAt }
            }
            withAnimation(Motion.smooth) {
                if let answer { priceSearch = answer }
                isAskingPrices = false
            }
        }
    }
}

private struct PriceAnswer: View {
    @Environment(AppModel.self) private var model
    let result: PriceSearch

    var body: some View {
        if result.prices.isEmpty, result.past.isEmpty {
            Text("Non trovo niente su «\(result.question)». Prova con altre parole.")
                .font(.df(.callout)).foregroundStyle(.secondary)
                .padding(.leading, 14)
        } else {
            VStack(alignment: .leading, spacing: 14) {
                Text(result.summary)
                    .font(.df(.body))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, 14)
                HStack(alignment: .top, spacing: 16) {
                    column("Nel listino", result.prices.compactMap { model.store.price($0.id) }, empty: "Non è nel listino.") { item in
                        AnswerRow(title: item.description, detail: "\(item.code) · \(item.category)",
                                  price: "\(Format.currency(item.price)) / \(item.unit)") { model.priceSheet = .edit(item.id) }
                            .help("Apri la voce")
                    }
                    column("Nei preventivi passati", result.past.filter { model.quote($0.quoteID) != nil }, empty: "Mai usata in un preventivo.") { past in
                        let quote = model.quote(past.quoteID)!
                        AnswerRow(title: past.description,
                                  detail: [quote.code, quote.clientName, Format.date(quote.createdAt)].compactMap(\.self).joined(separator: " · "),
                                  price: "\(Format.currency(past.price)) / \(past.unit)", status: quote.status) { model.openQuote(quote.id) }
                            .help("\(SheetNumber.text(past.quantity)) \(past.unit) in «\(quote.title)»: apri il preventivo")
                    }
                }
            }
        }
    }

    private func column<Item: Identifiable>(_ title: String, _ items: [Item], empty: String,
                                            @ViewBuilder row: @escaping (Item) -> some View) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(items.isEmpty ? title : "\(title) (\(items.count))")
                .font(.df(.callout).weight(.semibold)).foregroundStyle(.secondary).padding(.leading, 14)
            if items.isEmpty {
                Text(empty).font(.df(.callout)).foregroundStyle(.tertiary).padding(.leading, 14).padding(.vertical, 6)
            } else {
                VStack(spacing: 0) { ForEach(items) { row($0) } }.listCard()
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }
}

private struct AnswerRow: View {
    let title, detail, price: String
    var status: QuoteStatus?
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            RowShell(isSelected: false) {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title).font(.df(.callout).weight(.medium)).lineLimit(1)
                        HStack(spacing: 6) {
                            if let status {
                                Circle().fill(status.color).frame(width: 7, height: 7).accessibilityLabel(status.label)
                            }
                            Text(detail).lineLimit(1)
                        }
                        .font(.df(.footnote)).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 8)
                    Text(price).font(.df(.callout).weight(.semibold)).monospacedDigit().fixedSize()
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
            }
        }
        .buttonStyle(.plain)
    }
}
