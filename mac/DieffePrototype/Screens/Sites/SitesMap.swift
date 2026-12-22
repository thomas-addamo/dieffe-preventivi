import MapKit
import SwiftUI

/// La mappa dei cantieri: un segnaposto per cantiere con l'avanzamento, nel
/// colore dello stato. Quello scelto si apre in un riquadro di vetro.
struct SitesMap: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let sites: [SiteEntry]
    @Binding var selection: String?
    @State private var camera: MapCameraPosition = .automatic
    @Namespace private var scope

    private var chosen: SiteEntry? { sites.first { $0.id == selection } }

    var body: some View {
        Map(position: $camera, interactionModes: [.pan, .zoom], selection: $selection, scope: scope) {
            ForEach(sites) { site in
                if let place = site.place {
                    Annotation(site.record.name, coordinate: place, anchor: .bottom) {
                        SitePin(entry: site, isSelected: site.id == selection)
                    }
                    .annotationTitles(.hidden)
                    .tag(site.id)
                }
            }
        }
        .mapStyle(.standard(elevation: .flat, emphasis: .muted, pointsOfInterest: .excludingAll))
        .mapControlVisibility(.hidden)
        .overlay { PassesScrollToPage() }
        .overlay(alignment: .bottomTrailing) {
            MapZoomStepper(scope: scope).mapControlVisibility(.visible).padding(12)
        }
        // Sopra il marchio di Mappe, che deve restare leggibile.
        .overlay(alignment: .bottomLeading) { legend.padding(.horizontal, 10).padding(.bottom, 30) }
        .overlay(alignment: .topLeading) {
            if let chosen {
                SiteMapCard(entry: chosen) { select(nil) }
                    .id(chosen.id)
                    .padding(12)
                    .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .topLeading)))
            }
        }
        .mapScope(scope)
        .clipShape(.rect(cornerRadius: Theme.cardRadius))
        .overlay { RoundedRectangle(cornerRadius: Theme.cardRadius).strokeBorder(Theme.hairline, lineWidth: 0.5) }
        .animation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion), value: selection)
        .onChange(of: selection) { _, _ in
            guard let place = chosen?.place else { return }
            withAnimation(reduceMotion ? nil : .smooth(duration: 0.6)) {
                // Il centro sta un po' più a sinistra: il riquadro non copre il segnaposto.
                camera = .camera(MapCamera(centerCoordinate: .init(latitude: place.latitude + 0.003, longitude: place.longitude - 0.008), distance: 7_000))
            }
        }
        // Un altro filtro mostra altri cantieri: la mappa li inquadra tutti.
        .onChange(of: sites.map(\.id)) { _, _ in
            guard selection == nil else { return }
            withAnimation(reduceMotion ? nil : .smooth(duration: 0.6)) { camera = .automatic }
        }
    }

    private func select(_ id: String?) { selection = id }

    private var legend: some View {
        ViewThatFits(in: .horizontal) {
            legendRow
            Color.clear.frame(width: 0, height: 0)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var legendRow: some View {
        HStack(spacing: 12) {
            ForEach([SiteHealth.onTrack, .atRisk, .late, .notStarted, .pending], id: \.self) { HealthBadge(health: $0, plain: true) }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .glassEffect(.regular, in: .capsule)
    }
}

extension SiteEntry {
    var place: CLLocationCoordinate2D? {
        guard let latitude = record.latitude, let longitude = record.longitude else { return nil }
        return CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}

/// Il segnaposto: cerchio con la percentuale e una punta. In attesa, un punto.
private struct SitePin: View {
    let entry: SiteEntry
    let isSelected: Bool

    var body: some View {
        let color = entry.archive == nil ? entry.metrics.health.color : SiteHealth.done.color
        let size: CGFloat = isSelected ? 40 : 33
        VStack(spacing: -3) {
            Circle()
                .fill(color.gradient)
                .stroke(.white, lineWidth: 2.5)
                .frame(width: size, height: size)
                .overlay {
                    Text(entry.isPending ? "•" : "\(Int(entry.metrics.progress.rounded()))")
                        .font(.system(size: isSelected ? 14.5 : 12.5, weight: .bold))
                        .monospacedDigit()
                        .foregroundStyle(.white)
                }
                .zIndex(1)
            Triangle().fill(color).frame(width: 12, height: 9)
        }
        .shadow(color: .black.opacity(0.25), radius: 3, y: 1.5)
        .animation(Motion.glass, value: isSelected)
        .accessibilityLabel("\(entry.record.name), \(entry.metrics.health.label)")
    }

    private struct Triangle: Shape {
        func path(in rect: CGRect) -> Path {
            Path { path in
                path.move(to: CGPoint(x: rect.minX, y: rect.minY))
                path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
                path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
                path.closeSubpath()
            }
        }
    }
}

/// Il riquadro del cantiere scelto sulla mappa.
private struct SiteMapCard: View {
    @Environment(AppModel.self) private var model
    let entry: SiteEntry
    let close: () -> Void

    var body: some View {
        let metrics = entry.metrics
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 6) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.record.name).font(.df(.body).weight(.semibold)).lineLimit(2)
                    Text("\(entry.clientName) · \(entry.record.address ?? "Indirizzo mancante")")
                        .font(.df(.footnote))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Button("Chiudi", systemImage: "xmark", action: close)
                    .buttonStyle(RowIconButtonStyle())
                    .help("Chiudi")
                    .padding(.top, -4)
                    .padding(.trailing, -6)
            }
            HStack {
                SiteStateBadge(entry: entry)
                Spacer()
                if !entry.isPending {
                    Text("\(Int(metrics.progress.rounded()))%").font(.df(.callout).weight(.bold)).monospacedDigit()
                }
            }
            if entry.isActive {
                ProgressLine(value: metrics.progress, expected: metrics.expected, color: metrics.health.color)
            }
            VStack(alignment: .leading, spacing: 4) {
                if metrics.toInvoice > 0 {
                    Text("Da fatturare: \(Format.currency(metrics.toInvoice))")
                        .fontWeight(.semibold)
                        .monospacedDigit()
                        .foregroundStyle(Theme.extraInk)
                }
                if let next = entry.record.events.filter({ $0.lastDay >= Day.today }).min(by: { $0.day < $1.day }) {
                    Text("\(Day.short(next.day)) · \(next.title)").foregroundStyle(.secondary).lineLimit(1)
                }
            }
            .font(.df(.footnote))
            HStack(spacing: 8) {
                Button("Apri cantiere") { model.openSite(entry.id) }.buttonStyle(.glassProminent)
                Button("Indicazioni", systemImage: "arrow.triangle.turn.up.right.diamond") { ClientLinks.directions(to: entry.record) }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.glass)
                    .help("Indicazioni stradali in Mappe")
                if let phone = entry.client?.phone {
                    Button("Chiama il cliente", systemImage: "phone") { ClientLinks.call(phone) }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.glass)
                        .help("Chiama \(entry.clientName)")
                }
            }
            .barControls()
        }
        .padding(14)
        .frame(width: 272)
        .glassEffect(.regular, in: .rect(cornerRadius: 18))
    }
}
