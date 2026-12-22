import SwiftUI

/// «Nuovo lavoro extra»: si sceglie il preventivo e l'extra si apre subito,
/// come oggi. Si può fare tutto da tastiera: si scrive, ↑↓, Invio.
struct NewExtraSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""
    /// La riga su cui agisce Invio; segue anche il puntatore.
    @State private var highlighted: String?
    @State private var arrowTarget: String?
    @FocusState private var searching: Bool

    private var choices: [QuoteSummary] {
        let needle = search.trimmingCharacters(in: .whitespaces)
        return model.quotes.filter { !$0.isExtra }
            .filter {
                needle.isEmpty || $0.title.localizedStandardContains(needle) || $0.code.localizedStandardContains(needle)
                    || ($0.clientName?.localizedStandardContains(needle) ?? false)
            }
            .sorted { $0.createdAt > $1.createdAt }
    }

    var body: some View {
        let choices = self.choices
        let extras = Dictionary(grouping: model.quotes.filter(\.isExtra)) { $0.parentID ?? "" }.mapValues(\.count)
        VStack(alignment: .leading, spacing: 0) {
            Text("Nuovo lavoro extra")
                .font(.dfSerif(size: 24))
                .accessibilityAddTraits(.isHeader)
            Text("Scegli il preventivo a cui aggiungere lavorazioni extra. Cliente, cantiere e IVA vengono ripresi in automatico.")
                .font(.df(.callout))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 6)
            searchField(choices)
                .padding(.top, 16)
            list(choices, extras: extras)
                .padding(.top, 12)
            HStack {
                Text("Invio crea il lavoro extra e lo apre")
                    .font(.df(.caption))
                    .foregroundStyle(.tertiary)
                Spacer()
                Button("Annulla", role: .cancel) { dismiss() }
                    .buttonStyle(.glass)
                    .controlSize(.large)
                    .keyboardShortcut(.cancelAction)
            }
            .padding(.top, 16)
        }
        .padding(24)
        .frame(width: 580)
        .onAppear {
            searching = true
            highlighted = choices.first?.id
        }
        .onChange(of: search) { highlighted = self.choices.first?.id }
    }

    private func searchField(_ choices: [QuoteSummary]) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField("Cerca per titolo, codice o cliente", text: $search)
                .textFieldStyle(.plain)
                .focused($searching)
                .onKeyPress(.downArrow) { move(1, in: choices) }
                .onKeyPress(.upArrow) { move(-1, in: choices) }
                .onSubmit { if let highlighted { model.openNewExtra(of: highlighted) } }
            if !search.isEmpty {
                Button("Cancella", systemImage: "xmark.circle.fill") { search = "" }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.plain)
                    .foregroundStyle(.tertiary)
            }
        }
        .font(.df(.body))
        .padding(.horizontal, 12)
        .frame(height: 36)
        .background(Color.primary.opacity(0.06), in: .capsule)
    }

    private func list(_ choices: [QuoteSummary], extras: [String: Int]) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(choices) { quote in
                        choice(quote, extras: extras[quote.id] ?? 0)
                            .id(quote.id)
                    }
                }
                .padding(4)
            }
            .overlay {
                if choices.isEmpty { ContentUnavailableView.search(text: search) }
            }
            // Solo con le frecce: con il puntatore la riga è già lì, e l'elenco non deve muoversi.
            .onChange(of: arrowTarget) { _, id in if let id { proxy.scrollTo(id) } }
            .onChange(of: search) { arrowTarget = nil }
        }
        .frame(height: 340)
        .background(Theme.cardFill, in: .rect(cornerRadius: Theme.cardRadius))
        .clipShape(.rect(cornerRadius: Theme.cardRadius))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.cardRadius).strokeBorder(Theme.hairline, lineWidth: 0.5)
        }
    }

    private func choice(_ quote: QuoteSummary, extras: Int) -> some View {
        Button { model.openNewExtra(of: quote.id) } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(quote.code)
                            .font(.system(size: 12, weight: .semibold, design: .monospaced))
                            .foregroundStyle(Color.accentColor)
                        if extras > 0 {
                            Text("+\(extras) extra")
                                .font(.df(.caption2).weight(.semibold))
                                .foregroundStyle(Theme.extraInk)
                        }
                    }
                    Text(quote.title)
                        .font(.df(.body).weight(.medium))
                        .lineLimit(1)
                    Text(quote.clientName ?? "Nessun cliente")
                        .font(.df(.callout))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                StatusBadge(status: quote.status)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(Color.accentColor.opacity(highlighted == quote.id ? 0.13 : 0), in: .rect(cornerRadius: 10))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { if $0 { highlighted = quote.id } }
        .accessibilityLabel("\(quote.title), \(quote.code), \(quote.clientName ?? "nessun cliente"), \(quote.status.label)")
        .accessibilityHint("Crea un lavoro extra di questo preventivo")
    }

    private func move(_ step: Int, in choices: [QuoteSummary]) -> KeyPress.Result {
        guard !choices.isEmpty else { return .ignored }
        let current = choices.firstIndex { $0.id == highlighted } ?? (step > 0 ? -1 : choices.count)
        highlighted = choices[min(max(current + step, 0), choices.count - 1)].id
        arrowTarget = highlighted
        return .handled
    }
}
