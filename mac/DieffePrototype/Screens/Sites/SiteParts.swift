import AppKit
import SwiftUI

// I pezzi in comune tra l'elenco dei cantieri, la mappa e la pagina di un cantiere.

/// «● In tempo», nel colore dello stato.
struct HealthBadge: View {
    let health: SiteHealth
    var plain = false

    var body: some View {
        HStack(spacing: 5) {
            Circle().fill(health.color).frame(width: 7, height: 7)
            Text(health.label)
                .foregroundStyle(plain ? Color.primary : health.ink)
        }
        .font(.df(.caption).weight(plain ? .medium : .semibold))
        .padding(.horizontal, plain ? 0 : 8)
        .padding(.vertical, plain ? 0 : 2)
        .background { if !plain { Capsule().fill(health.color.opacity(0.14)) } }
        .fixedSize()
    }
}

/// Lo stato, oppure perché il cantiere è in archivio.
struct SiteStateBadge: View {
    let entry: SiteEntry

    var body: some View {
        switch entry.archive {
        case .completed(let day): TagLabel(text: "Concluso il \(Day.short(day))", color: SiteHealth.done.ink)
        case .withdrawn: TagLabel(text: "Preventivo ritirato", color: SiteHealth.done.ink)
        case nil: HealthBadge(health: entry.metrics.health)
        }
    }
}

/// Codice di un preventivo del cantiere; arancio se è un lavoro extra.
struct QuoteCodeTag: View {
    let quote: QuoteSummary

    var body: some View {
        Text(quote.code)
            .font(.df(.caption).weight(.medium))
            .monospacedDigit()
            .foregroundStyle(quote.isExtra ? Theme.extraInk : .secondary)
            .padding(.horizontal, 6)
            .padding(.vertical, 1.5)
            .background(quote.isExtra ? Color.orange.opacity(0.13) : .primary.opacity(0.06), in: .capsule)
            .fixedSize()
    }
}

/// Quattro tacche: dal verde (semplice) al rosso (serve il suolo pubblico).
struct LogisticsDots: View {
    let level: Int
    private var tone: Color { [Color.green, .yellow, .orange, .red][level - 1] }

    var body: some View {
        HStack(spacing: 2) {
            ForEach(1...4, id: \.self) { step in
                Capsule().fill(step <= level ? tone : Color.primary.opacity(0.12)).frame(width: 4, height: 10)
            }
        }
        .accessibilityHidden(true)
    }
}

/// Titolo di una parte della pagina.
struct PageHeading: View {
    let text: String
    var symbol: String?

    var body: some View {
        HStack(spacing: 7) {
            if let symbol {
                Image(systemName: symbol).font(.system(size: 14, weight: .semibold)).foregroundStyle(Color.accentColor)
            }
            Text(text).font(.df(.title3).weight(.semibold))
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// Un consiglio dell'IA, con il pallino della priorità.
struct AdviceText: View {
    let advice: SiteAdvice
    var site: String?
    var lines: Int?

    private var color: Color {
        switch advice.priority {
        case .high: .red
        case .medium: .orange
        case .low: .blue
        }
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Circle().fill(color).frame(width: 7, height: 7)
                .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 4.5 }
                .accessibilityLabel(["Priorità alta", "Priorità media", "Priorità bassa"][advice.priority.rawValue])
            VStack(alignment: .leading, spacing: 2) {
                Text(advice.title)
                    .font(.df(.callout).weight(.semibold))
                    .lineLimit(lines == nil ? nil : 1)
                Text(advice.body)
                    .font(.df(.callout))
                    .foregroundStyle(.secondary)
                    .lineLimit(lines)
                if let site { Text(site).font(.df(.caption)).foregroundStyle(.tertiary).lineLimit(1) }
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Riga aperta sulla pagina che si accende al passaggio del puntatore.
struct SoftRowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { StyleBody(configuration: configuration) }

    private struct StyleBody: View {
        let configuration: Configuration
        @State private var hovering = false

        var body: some View {
            configuration.label
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(.primary.opacity(configuration.isPressed ? 0.09 : hovering ? 0.05 : 0), in: .rect(cornerRadius: 8))
                .contentShape(.rect(cornerRadius: 8))
                .padding(.horizontal, -8)
                .onHover { hovering = $0 }
                .animation(Motion.snappy, value: hovering)
        }
    }
}

extension ClientLinks {
    /// Le indicazioni stradali, nell'app Mappe del Mac.
    static func directions(to site: SiteRecord) {
        var parts = URLComponents(string: "maps://")!
        let place = if let latitude = site.latitude, let longitude = site.longitude { "\(latitude),\(longitude)" } else { site.address ?? "" }
        parts.queryItems = [URLQueryItem(name: "daddr", value: place)]
        if let url = parts.url { NSWorkspace.shared.open(url) }
    }
}

/// La rotella del mouse sopra la mappa deve scorrere la pagina, non la mappa:
/// uno strato invisibile prende solo la rotella e la passa a chi sta sotto.
struct PassesScrollToPage: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { Shield() }
    func updateNSView(_ view: NSView, context: Context) {}

    private final class Shield: NSView {
        override func hitTest(_ point: NSPoint) -> NSView? {
            guard NSApp.currentEvent?.type == .scrollWheel else { return nil }
            return super.hitTest(point)
        }
    }
}
