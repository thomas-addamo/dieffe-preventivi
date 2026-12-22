import SwiftUI

/// Le novità della versione installata (`changelog.ts`).
struct NewsPage: View {
    private struct Item: Identifiable {
        let symbol: String, title: String, text: String
        var id: String { title }
    }

    private let items: [Item] = [
        .init(symbol: "macbook", title: "Un'app fatta per il Mac", text: "Riscritta da zero: finestre, schede, menu e scorciatoie sono quelle del Mac."),
        .init(symbol: "square.on.square", title: "Preventivi nelle schede", text: "Tieni aperti più preventivi e cantieri uno accanto all'altro."),
        .init(symbol: "bolt", title: "Tutto più veloce", text: "Elenchi lunghi, ricerca e pannelli si muovono senza attese."),
        .init(symbol: "circle.lefthalf.filled", title: "Chiaro, scuro o automatico", text: "Si cambia accanto alla campanella."),
        .init(symbol: "wifi.slash", title: "Anche senza connessione", text: "I dati restano a portata di mano e le modifiche partono quando torna la rete."),
        .init(symbol: "arrow.down.circle", title: "Si aggiorna da sola", text: "Le versioni nuove arrivano in silenzio e si installano quando chiudi l'app."),
    ]

    var body: some View {
        SettingsForm {
            Section {
                ForEach(items) { item in
                    HStack(alignment: .top, spacing: 14) {
                        Image(systemName: item.symbol)
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(Theme.accentInk)
                            .frame(width: 34, height: 34)
                            .background(Color.accentColor.opacity(0.12), in: .circle)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.title).font(.df(.footnote).weight(.semibold))
                            Text(item.text).font(.df(.caption2)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.vertical, 4)
                    .accessibilityElement(children: .combine)
                }
            } header: {
                Text("Versione \(AppInfo.version)").font(.dfSerif(size: 20)).foregroundStyle(.primary).padding(.bottom, 4)
            }
        }
    }
}

struct AboutPage: View {
    @State private var showsLicence = false

    var body: some View {
        ScrollView {
            VStack(spacing: 6) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 96, height: 96).accessibilityHidden(true)
                Text("Dieffe Preventivi").font(.dfSerif(size: 22))
                Text("Versione \(AppInfo.version)").font(.df(.caption2)).foregroundStyle(.secondary)
                Text(AppInfo.copyright).font(.df(.caption2)).foregroundStyle(.secondary).multilineTextAlignment(.center)
                UpdateStatusRow().padding(.top, 14)
                Button("Licenza dei caratteri") { showsLicence = true }.buttonStyle(.glass).padding(.top, 14)
                ThoaddSignature().padding(.top, 10)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 44)
        }
        .background(Theme.pageFill)
        .sheet(isPresented: $showsLicence) { LicenceSheet() }
    }
}

private struct LicenceSheet: View {
    @Environment(\.dismiss) private var dismiss
    private let text = Bundle.main.url(forResource: "OFL", withExtension: "txt", subdirectory: "Fonts")
        .flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? "Dieffe Serif, SIL Open Font License 1.1."

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Licenza dei caratteri").font(.dfSerif(size: 24)).accessibilityAddTraits(.isHeader)
            ScrollView {
                Text(verbatim: text).font(.df(.footnote)).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading).padding(14)
            }
            .background(.primary.opacity(0.04), in: .rect(cornerRadius: 14))
            HStack {
                Spacer()
                Button("Chiudi") { dismiss() }.buttonStyle(.glassProminent).controlSize(.large).keyboardShortcut(.cancelAction)
            }
        }
        .padding(24)
        .frame(width: 560, height: 480)
        .buttonBorderShape(.capsule)
    }
}
