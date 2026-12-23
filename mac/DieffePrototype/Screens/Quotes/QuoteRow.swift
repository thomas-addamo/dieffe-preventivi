import SwiftUI

/// Etichetta dello stato, come sull'iPhone (`StatusBadge` di Components.swift).
/// Su una riga selezionata (fondo blu) diventa bianca, come i simboli del Finder.
struct StatusBadge: View {
    let status: QuoteStatus
    @Environment(\.backgroundProminence) private var prominence

    var body: some View {
        let onAccent = prominence == .increased
        Text(status.label)
            .font(.df(.caption).weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .foregroundStyle(onAccent ? Color.white : status.color)
            .background((onAccent ? Color.white.opacity(0.2) : status.color.opacity(0.14)), in: Capsule())
            .contentTransition(.interpolate)
    }
}

/// Larghezze fisse delle colonne a destra, così stato, data e importo sono
/// in colonna su tutte le righe dell'elenco.
enum QuoteRowMetrics {
    static let icon: CGFloat = 34
    static let status: CGFloat = 92
    static let date: CGFloat = 96
    static let total: CGFloat = 116
    /// Sotto questa larghezza la data va sotto il titolo.
    static let compactWidth: CGFloat = 640
}

/// Una riga dell'elenco dei preventivi: la `QuoteRow` dell'iPhone allargata
/// per il Mac, con stato, data e importo in colonne a destra.
///
///     [▣]  P-2026-117 🔗                      [Inviato]   19 dic 2026   64.200,00 €
///          Rifacimento facciata condominio via Roma 12
///          👤 Condominio Le Querce  +1 extra ⌄
struct QuoteListRow: View {
    let quote: QuoteSummary
    var isSelected = false
    var extrasCount = 0
    var extrasExpanded = false
    var toggleExtras: (() -> Void)?
    var compact = false
    /// Sotto il suo preventivo (pagina Lavori extra): senza cliente né etichetta «Extra», già chiari.
    var nested = false
    @Environment(\.backgroundProminence) private var prominence

    private var onAccent: Bool { prominence == .increased }
    private var tint: Color { quote.isExtra ? .orange : quote.status.color }

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            icon
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(quote.code)
                        .font(.system(size: 12.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(onAccent ? AnyShapeStyle(.white.opacity(0.85)) : AnyShapeStyle(nested ? Theme.extraInk : Color.accentColor))
                    if quote.isExtra && !nested {
                        tag("Extra", .orange)
                    }
                    if quote.publicLinkActive {
                        Image(systemName: "link")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(onAccent ? .white : .blue)
                            .help("Link pubblico attivo")
                            .accessibilityLabel("Link pubblico attivo")
                    }
                }
                Text(quote.title)
                    .font(.df(.body).weight(.semibold))
                    .lineLimit(1)
                if !nested || compact {
                    HStack(spacing: 8) {
                        if !nested {
                            Label(quote.clientName ?? "Nessun cliente", systemImage: "person")
                                .labelStyle(.titleAndIcon)
                                .lineLimit(1)
                        }
                        if compact {
                            if !nested { Text("·") }
                            Text(Format.date(quote.createdAt)).monospacedDigit().lineLimit(1)
                        }
                        if extrasCount > 0 { extrasButton }
                    }
                    .font(.df(.callout))
                    .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            StatusBadge(status: quote.status)
                .frame(width: QuoteRowMetrics.status, alignment: .leading)
            if !compact {
                Text(Format.date(quote.createdAt))
                    .font(.df(.callout))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .frame(width: QuoteRowMetrics.date, alignment: .leading)
            }
            Text(Format.currency(quote.total))
                .font(.df(.body).weight(.bold))
                .monospacedDigit()
                .lineLimit(1)
                .contentTransition(.numericText(value: quote.total))
                .frame(width: QuoteRowMetrics.total, alignment: .trailing)
        }
        .padding(.vertical, 7)
        .padding(.horizontal, 7)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    /// Selezionata, l'icona diventa una spunta su fondo blu.
    private var icon: some View {
        let symbol = isSelected ? "checkmark" : (quote.isExtra ? "doc.badge.plus" : "doc.text")
        let fill: Color = isSelected ? .accentColor : tint.opacity(0.13)
        let ink: Color = isSelected ? .white : tint
        return Image(systemName: symbol)
            .font(.system(size: isSelected ? 13 : 15, weight: isSelected ? .bold : .medium))
            .contentTransition(.symbolEffect(.replace))
            .foregroundStyle(ink)
            .frame(width: QuoteRowMetrics.icon, height: QuoteRowMetrics.icon)
            .background(fill, in: .rect(cornerRadius: 9))
            .animation(Motion.snappy, value: isSelected)
    }

    private func tag(_ text: String, _ color: Color) -> some View {
        Text(text)
            .font(.df(.caption2).weight(.semibold))
            .padding(.horizontal, 6)
            .padding(.vertical, 1)
            .foregroundStyle(onAccent ? .white : color)
            .background((onAccent ? Color.white.opacity(0.2) : color.opacity(0.14)), in: Capsule())
    }

    /// «+1 extra ⌄», come sull'iPhone: apre e chiude i lavori extra sotto la riga.
    private var extrasButton: some View {
        Button {
            toggleExtras?()
        } label: {
            HStack(spacing: 3) {
                Text("+\(extrasCount) extra")
                Image(systemName: "chevron.down")
                    .font(.system(size: 8, weight: .bold))
                    .rotationEffect(.degrees(extrasExpanded ? 180 : 0))
            }
            .font(.df(.caption).weight(.semibold))
            .padding(.horizontal, 7)
            .padding(.vertical, 1)
            .foregroundStyle(onAccent ? .white : .orange)
            .background((onAccent ? Color.white.opacity(0.2) : Color.orange.opacity(0.14)), in: Capsule())
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(extrasExpanded ? "Nascondi lavori extra" : "Mostra lavori extra")
    }
}
