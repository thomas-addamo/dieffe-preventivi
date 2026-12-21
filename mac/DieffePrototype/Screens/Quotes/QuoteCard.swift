import SwiftUI

/// Etichetta dello stato, come sull'iPhone (`StatusBadge` di Components.swift).
struct StatusBadge: View {
    let status: QuoteStatus

    var body: some View {
        Text(status.label)
            .font(.df(.caption).weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .foregroundStyle(status.color)
            .background(status.color.opacity(0.14), in: Capsule())
            .contentTransition(.interpolate)
    }
}

/// Un preventivo nell'archivio: la riga dell'iPhone (`QuoteRow`) diventata
/// scheda. Il clic seleziona, il doppio clic apre, come nel Finder.
/// Selezionata: bordo blu e l'icona diventa una spunta.
struct QuoteCard: View {
    let quote: QuoteSummary
    let extras: [QuoteSummary]
    let isSelected: Bool
    @State private var hovering = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var tint: Color { quote.isExtra ? .orange : quote.status.color }

    private var symbol: String {
        if isSelected { return "checkmark" }
        return quote.isExtra ? "doc.badge.plus" : "doc.text"
    }

    /// Selezionata, l'icona diventa una spunta su fondo blu, come le Foto.
    private var icon: some View {
        let fill: Color = isSelected ? .accentColor : tint.opacity(0.13)
        let ink: Color = isSelected ? .white : tint
        return Image(systemName: symbol)
            .font(.system(size: isSelected ? 13 : 15, weight: isSelected ? .bold : .medium))
            .contentTransition(.symbolEffect(.replace))
            .foregroundStyle(ink)
            .frame(width: 32, height: 32)
            .background(fill, in: .rect(cornerRadius: 9))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 10) {
                icon
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 5) {
                        Text(quote.code)
                            .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                            .foregroundStyle(Color.accentColor)
                        if quote.publicLinkActive {
                            Image(systemName: "link")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(.blue)
                                .help("Link pubblico attivo")
                                .accessibilityLabel("Link pubblico attivo")
                        }
                    }
                    Text(Format.date(quote.createdAt))
                        .font(.df(.caption))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 4)
                StatusBadge(status: quote.status)
            }

            Text(quote.title)
                .font(.df(.body).weight(.semibold))
                .lineLimit(2, reservesSpace: true)
                .multilineTextAlignment(.leading)

            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Label(quote.clientName ?? "Nessun cliente", systemImage: "person")
                    .labelStyle(.titleAndIcon)
                    .font(.df(.callout))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                if !extras.isEmpty {
                    Text("+\(extras.count) extra")
                        .font(.df(.caption).weight(.semibold))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 1)
                        .foregroundStyle(.orange)
                        .background(Color.orange.opacity(0.14), in: Capsule())
                        .help(extras.map { "\($0.code) · \($0.title) · \(Format.compactCurrency($0.total))" }.joined(separator: "\n"))
                }
                Spacer(minLength: 4)
                Text(Format.currency(quote.total))
                    .font(.df(.body).weight(.bold))
                    .monospacedDigit()
                    .contentTransition(.numericText(value: quote.total))
            }
        }
        .padding(14)
        .background(Theme.cardFill, in: .rect(cornerRadius: Theme.cardRadius))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.cardRadius)
                .fill(Color.accentColor.opacity(isSelected ? 0.06 : 0))
                .allowsHitTesting(false)
        }
        .overlay {
            RoundedRectangle(cornerRadius: Theme.cardRadius)
                .strokeBorder(isSelected ? AnyShapeStyle(Color.accentColor)
                              : AnyShapeStyle(Color.primary.opacity(hovering ? 0.16 : 0)),
                              lineWidth: isSelected ? 1.5 : 0.5)
        }
        .overlay {
            RoundedRectangle(cornerRadius: Theme.cardRadius)
                .strokeBorder(Theme.hairline, lineWidth: 0.5)
                .opacity(isSelected || hovering ? 0 : 1)
        }
        .shadow(color: .black.opacity(hovering && !reduceMotion ? 0.07 : 0), radius: 10, y: 4)
        .offset(y: hovering && !reduceMotion ? -1 : 0)
        .contentShape(.rect(cornerRadius: Theme.cardRadius))
        .onHover { hovering = $0 }
        .animation(Motion.resolve(Motion.snappy, reduceMotion: reduceMotion), value: hovering)
        .animation(Motion.resolve(Motion.snappy, reduceMotion: reduceMotion), value: isSelected)
        .animation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion), value: quote.status)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityHint("Doppio clic per aprire")
        .accessibilityValue(isSelected ? "Selezionato" : "")
    }
}
