import SwiftUI

/// La pagina Preventivi. Per ora: «Aperti di recente» in cima (spostati qui
/// dalla Home, decisione di Thomas del 2026-12-21). Sotto arriverà l'archivio
/// a schede con filtri e selezione multipla (PROGETTO.md §7.3).
struct QuotesScreen: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                RecentQuotesStrip()
                VStack(spacing: 10) {
                    Image(systemName: "rectangle.grid.2x2")
                        .font(.system(size: 34, weight: .light))
                        .foregroundStyle(.tint)
                    Text("Archivio dei preventivi")
                        .font(.dfSerif(size: 22))
                    Text("Le schede con filtri per stato arrivano nel prossimo passo del prototipo.")
                        .font(.df(.callout))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 60)
            }
            .padding(.horizontal, 32)
            .padding(.top, 20)
            .padding(.bottom, 40)
        }
    }
}
