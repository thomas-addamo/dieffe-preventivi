import SwiftUI

/// Il prezzo proposto dall'assistente, sotto la voce che si sta scrivendo (come sul sito).
struct PriceHintRow: View {
    let hint: Assistant.Suggestion
    let itemID: String
    let model: QuoteEditorModel
    let metrics: EditorMetrics
    @State private var isOpen = false

    private var price: String {
        "\(Format.currency(hint.unitPrice)) / \(hint.unitOfMeasure)" + (hint.suggestedQuantity.map { " × \(ItalianNumber.string($0))" } ?? "")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                AssistantOrb(size: 15)
                if let label = hint.shortLabel { Text(label).lineLimit(1).help(label) }
                Text(price).fontWeight(.semibold).monospacedDigit().fixedSize()
                TagLabel(text: hint.source, color: hint.priceSource == "storico" ? .accentColor : .orange).fixedSize()
                Button(isOpen ? "Chiudi" : "Perché?") { withAnimation(Motion.smooth) { isOpen.toggle() } }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .fixedSize()
                Spacer(minLength: 0)
                Button("Applica") { model.useHint(itemID) }.buttonStyle(.glass)
                Button("Ignora") { model.closeHint(itemID, forGood: true) }.buttonStyle(.plain).foregroundStyle(.secondary)
                Button("Non suggerire più prezzi", systemImage: "eye.slash") { model.stopHints() }
                    .buttonStyle(RowIconButtonStyle())
                    .help("Non suggerire più prezzi mentre scrivo (si riaccende da Impostazioni)")
            }
            if isOpen {
                VStack(alignment: .leading, spacing: 6) {
                    if let reason = hint.reasoning { Text(reason) }
                    if let details = hint.details { Text(details) }
                    if let full = hint.improvedDescription, !full.isEmpty {
                        Button("Applica con la descrizione estesa") { model.useHint(itemID, fullText: true) }.buttonStyle(.glass).help(full)
                    }
                }
                .font(.df(.footnote))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .transition(.opacity)
            }
        }
        .font(.df(.callout))
        .padding(.leading, 12)
        .padding(.trailing, 8)
        .padding(.vertical, 6)
        .background(.purple.opacity(0.07), in: .rect(cornerRadius: 12))
        .padding(.leading, metrics.edge + metrics.number + metrics.gap)
        .padding(.trailing, metrics.edge)
        .padding(.bottom, 8)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Prezzo suggerito")
    }
}
