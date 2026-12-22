import SwiftUI

/// Ordinamenti dell'archivio, gli stessi dell'iPhone (`QuoteSort` di HomeView.swift).
enum QuoteSort: String, CaseIterable, Identifiable {
    case recent, updated, oldest, value, code, client

    var id: String { rawValue }

    var label: String {
        switch self {
        case .recent: "Più recenti"
        case .updated: "Modificati di recente"
        case .oldest: "Meno recenti"
        case .value: "Importo più alto"
        case .code: "Codice"
        case .client: "Cliente (A→Z)"
        }
    }

    func areInOrder(_ a: QuoteSummary, _ b: QuoteSummary) -> Bool {
        switch self {
        case .recent: a.createdAt > b.createdAt
        case .updated: a.updatedAt > b.updatedAt
        case .oldest: a.createdAt < b.createdAt
        case .value: a.total > b.total
        case .code: a.code.localizedStandardCompare(b.code) == .orderedDescending
        case .client: (a.clientName ?? "\u{FFFF}").localizedCompare(b.clientName ?? "\u{FFFF}") == .orderedAscending
        }
    }
}

/// Un preventivo con i suoi lavori extra (che non sono schede a sé), come sull'iPhone.
struct QuoteGroup: Identifiable {
    let quote: QuoteSummary
    let extras: [QuoteSummary]
    var id: String { quote.id }

    static func make(_ quotes: [QuoteSummary], search: String, status: QuoteStatus?,
                     client: String?, sort: QuoteSort) -> [QuoteGroup] {
        let ids = Set(quotes.map(\.id))
        let isChild = { (q: QuoteSummary) in q.isExtra && q.parentID.map(ids.contains) == true }
        let extrasByParent = Dictionary(grouping: quotes.filter(isChild)) { $0.parentID ?? "" }
        let needle = search.trimmingCharacters(in: .whitespaces)

        func matches(_ q: QuoteSummary) -> Bool {
            if !needle.isEmpty {
                let hit = q.title.localizedStandardContains(needle) || q.code.localizedStandardContains(needle)
                    || (q.clientName?.localizedStandardContains(needle) ?? false)
                if !hit { return false }
            }
            if let status, q.status != status { return false }
            if let client, q.clientName != client { return false }
            return true
        }

        return quotes
            .filter { !isChild($0) }
            .map { QuoteGroup(quote: $0, extras: (extrasByParent[$0.id] ?? []).sorted { $0.createdAt < $1.createdAt }) }
            .filter { matches($0.quote) || $0.extras.contains(where: matches) }
            .sorted { sort.areInOrder($0.quote, $1.quote) }
    }
}

/// La fila dei filtri, fissa in alto mentre si scorre l'archivio: le capsule
/// degli stati in vetro (quella scelta prende il colore dello stato e il vetro
/// «scivola» da una all'altra), poi cliente e ordinamento in tendine di sistema.
struct QuoteFilterBar: View {
    @Binding var status: QuoteStatus?
    @Binding var client: String?
    @Binding var sort: QuoteSort
    let counts: [QuoteStatus: Int]
    let total: Int
    let clients: [String]
    let newTitle: String
    let newHelp: String
    let new: () -> Void
    /// Solo nella pagina Preventivi.
    var importFile: (() -> Void)?
    @Namespace private var glass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Con la finestra stretta le tendine, e poi il pulsante, mostrano solo il
    /// simbolo (il nome resta nel suggerimento e per VoiceOver). Se non basta
    /// scorrono le capsule: la fila non deve mai allargare la finestra.
    var body: some View {
        ViewThatFits(in: .horizontal) {
            row(compactMenus: false, compactNew: false)
            row(compactMenus: true, compactNew: false)
            row(compactMenus: true, compactNew: true)
            HStack(spacing: 12) {
                ScrollView(.horizontal) { chips }.scrollIndicators(.hidden)
                controls(compactMenus: true, compactNew: true)
            }
        }
    }

    private func row(compactMenus: Bool, compactNew: Bool) -> some View {
        HStack(spacing: 12) {
            chips
            Spacer(minLength: 8)
            controls(compactMenus: compactMenus, compactNew: compactNew)
        }
    }

    private func controls(compactMenus: Bool, compactNew: Bool) -> some View {
        HStack(spacing: 8) {
            menus(compact: compactMenus)
            if let importFile {
                Button("Importa da file", systemImage: "square.and.arrow.down", action: importFile)
                    .labelStyle(compactMenus ? AnyLabelStyle(.iconOnly) : AnyLabelStyle(.titleAndIcon))
                    .buttonStyle(.glass)
                    .fixedSize()
                    .help("Importa un preventivo da un file (⌘O)")
            }
            Button(newTitle, systemImage: "plus", action: new)
                .labelStyle(compactNew ? AnyLabelStyle(.iconOnly) : AnyLabelStyle(.titleAndIcon))
                .buttonStyle(.glassProminent)
                .fixedSize()
                .help(newHelp)
        }
        .barControls()
    }

    private var chips: some View {
        GlassEffectContainer(spacing: 6) {
            HStack(spacing: 6) {
                chip(nil, "Tutti", total)
                ForEach(QuoteStatus.allCases) { item in
                    if let count = counts[item], count > 0 {
                        chip(item, item.pluralLabel, count)
                    }
                }
            }
        }
        .fixedSize()
    }

    private func chip(_ value: QuoteStatus?, _ title: String, _ count: Int) -> some View {
        GlassFilterChip(title: title, count: count, isSelected: status == value,
                        color: value?.color ?? .accentColor, id: value?.rawValue ?? "all", namespace: glass) {
            withAnimation(Motion.resolve(Motion.glass, reduceMotion: reduceMotion)) { status = value }
        }
    }

    private func menus(compact: Bool) -> some View {
        HStack(spacing: 8) {
            Menu {
                Picker("Cliente", selection: $client) {
                    Text("Tutti i clienti").tag(String?.none)
                    Divider()
                    ForEach(clients, id: \.self) { Text($0).tag(Optional($0)) }
                }
                .pickerStyle(.inline)
            } label: {
                Label(client ?? "Cliente", systemImage: client == nil ? "person" : "person.fill")
                    .labelStyle(compact ? AnyLabelStyle(.iconOnly) : AnyLabelStyle(.titleAndIcon))
                    .lineLimit(1)
            }
            .menuStyle(.button)
            .buttonStyle(.glass)
            .fixedSize()
            .help("Filtra per cliente")

            Menu {
                Picker("Ordina per", selection: $sort) {
                    ForEach(QuoteSort.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.inline)
            } label: {
                Label(sort.label, systemImage: "arrow.up.arrow.down")
                    .labelStyle(compact ? AnyLabelStyle(.iconOnly) : AnyLabelStyle(.titleAndIcon))
                    .lineLimit(1)
            }
            .menuStyle(.button)
            .buttonStyle(.glass)
            .fixedSize()
            .help("Ordina i preventivi")
        }
    }
}

/// Per scegliere tra solo simbolo e simbolo con nome senza duplicare la tendina.
struct AnyLabelStyle: LabelStyle {
    private let make: (Configuration) -> AnyView
    init<S: LabelStyle>(_ style: S) { make = { AnyView(Label($0).labelStyle(style)) } }
    func makeBody(configuration: Configuration) -> some View { make(configuration) }
}

/// Una capsula di filtro in vetro, con il suo contatore. Va messa in un
/// `GlassEffectContainer`: quella scelta prende il colore e il vetro «scivola».
struct GlassFilterChip: View {
    let title: String
    let count: Int
    let isSelected: Bool
    var color: Color = .accentColor
    let id: String
    let namespace: Namespace.ID
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Text(title)
                Text("\(count)")
                    .monospacedDigit()
                    .contentTransition(.numericText(value: Double(count)))
                    .opacity(0.7)
            }
            .font(.df(.callout).weight(.semibold))
            .lineLimit(1)
            .foregroundStyle(isSelected ? .white : .primary)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .glassEffect(isSelected ? .regular.tint(color).interactive() : .regular.interactive(), in: .capsule)
        .glassEffectID(id, in: namespace)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
