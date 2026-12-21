import SwiftUI

/// «Aperti di recente» in cima alla pagina Preventivi: le schede degli ultimi
/// preventivi aperti, che scorrono in orizzontale (con il trackpad o la rotella).
struct RecentQuotesStrip: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let quotes = model.recentQuotes
        if !quotes.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text("Aperti di recente")
                    .font(.df(.title3).weight(.semibold))
                    .accessibilityAddTraits(.isHeader)
                ScrollView(.horizontal) {
                    HStack(spacing: Theme.cardSpacing) {
                        ForEach(quotes) { quote in
                            RecentQuoteCard(quote: quote) { model.openQuote(quote.id) }
                        }
                    }
                    // Spazio per il sollevamento al passaggio del puntatore.
                    .padding(.vertical, 4)
                }
                .scrollIndicators(.never)
                .scrollClipDisabled()
                .animation(Motion.smooth, value: model.recentIDs)
            }
        }
    }
}

struct RecentQuoteCard: View {
    @Environment(AppModel.self) private var model
    let quote: QuoteSummary
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: quote.status.symbol)
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(quote.status.color)
                    Text(quote.code)
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 2)
                    Text(quote.status.label)
                        .font(.df(.caption).weight(.medium))
                        .foregroundStyle(quote.status.color)
                }
                Text(quote.title)
                    .font(.df(.body).weight(.semibold))
                    .lineLimit(2, reservesSpace: true)
                    .multilineTextAlignment(.leading)
                HStack {
                    Text(quote.clientName ?? "Nessun cliente")
                        .font(.df(.caption))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Text(Format.compactCurrency(quote.total))
                        .font(.df(.callout).weight(.bold))
                        .monospacedDigit()
                }
            }
            .frame(width: 228, alignment: .leading)
            .padding(14)
            .background {
                RoundedRectangle(cornerRadius: Theme.cardRadius)
                    .fill(Theme.cardFill)
                    .overlay(alignment: .top) {
                        LinearGradient(colors: [quote.status.color.opacity(0.16), .clear], startPoint: .top, endPoint: .bottom)
                            .frame(height: 46)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: Theme.cardRadius))
                    .overlay(RoundedRectangle(cornerRadius: Theme.cardRadius).strokeBorder(Theme.hairline, lineWidth: 0.5))
            }
            .contentShape(.rect(cornerRadius: Theme.cardRadius))
        }
        .buttonStyle(CardButtonStyle())
        .help("\(quote.code) · \(quote.title)")
        .contextMenu {
            Button("Apri", systemImage: "doc.text") { open() }
            Button("Copia codice", systemImage: "doc.on.doc") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(quote.code, forType: .string)
            }
            Divider()
            Button("Rimuovi dai recenti", systemImage: "minus.circle") { model.removeFromRecents(quote.id) }
        }
        .accessibilityLabel("\(quote.title), \(quote.status.label), \(quote.clientName ?? "nessun cliente"), \(Format.compactCurrency(quote.total))")
    }
}
