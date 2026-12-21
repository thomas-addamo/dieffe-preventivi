import SwiftUI

/// Barra laterale (PROGETTO.md §3.1): vetro di sistema, logo in cima, Nuovo
/// preventivo, sezioni, aperti di recente, amministrazione, utente in fondo.
struct Sidebar: View {
    @Environment(AppModel.self) private var model
    @State private var recentsExpanded = true
    @State private var adminExpanded = true

    var body: some View {
        @Bindable var model = model

        List(selection: $model.selection) {
            Section(AppSection.Group.lavoro.rawValue) {
                rows(.lavoro)
            }

            Section(AppSection.Group.strumenti.rawValue) {
                rows(.strumenti)
            }

            Section("Aperti di recente", isExpanded: $recentsExpanded) {
                ForEach(model.recentQuotes) { quote in
                    // Non selezionabile come sezione: il clic apre il preventivo
                    // (nel prototipo l'elenco Preventivi).
                    Button { model.selection = .preventivi } label: {
                        RecentQuoteRow(quote: quote)
                    }
                    .buttonStyle(.plain)
                }
            }

            if model.isAdmin {
                Section(AppSection.Group.admin.rawValue, isExpanded: $adminExpanded) {
                    rows(.admin)
                }
            }
        }
        .listStyle(.sidebar)
        .safeAreaBar(edge: .top, spacing: 0) { header }
        .safeAreaBar(edge: .bottom, spacing: 0) { footer }
        .navigationSplitViewColumnWidth(min: Theme.sidebarWidth.min,
                                        ideal: Theme.sidebarWidth.ideal,
                                        max: Theme.sidebarWidth.max)
    }

    @ViewBuilder
    private func rows(_ group: AppSection.Group) -> some View {
        ForEach(AppSection.allCases.filter { $0.group == group }) { section in
            Label(section.title, systemImage: section.symbol)
                .badge(model.badge(for: section))
                .tag(section)
        }
    }

    // MARK: In cima

    /// Logo e «Dieffe» con le grazie (come il menu laterale dell'iPhone),
    /// poi il pulsante principale in vetro tinto.
    private var header: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image("Logo")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 30, height: 30)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: -2) {
                    Text("Dieffe")
                        .font(.dfSerif(size: 22, weight: .semibold))
                    Text("Preventivi")
                        .font(.df(.caption))
                        .foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel("Dieffe Preventivi")
                .accessibilityAddTraits(.isHeader)
            }
            .padding(.horizontal, 6)

            Button {
                model.showNewQuote = true
            } label: {
                Label("Nuovo preventivo", systemImage: "plus")
                    .font(.df(.body).weight(.semibold))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.glassProminent)
            .controlSize(.large)
            .help("Nuovo preventivo (⌘N)")
        }
        .padding(.horizontal, 12)
        .padding(.top, 4)
        .padding(.bottom, 10)
    }

    // MARK: In fondo

    private var footer: some View {
        VStack(spacing: 6) {
            Button {
                model.selection = .cestino
            } label: {
                HStack {
                    Label("Cestino", systemImage: model.selection == .cestino ? "trash.fill" : "trash")
                    Spacer()
                    Text("\(model.badge(for: .cestino))")
                        .font(.df(.caption).monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                .font(.df(.body))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .background(model.selection == .cestino ? AnyShapeStyle(.fill.tertiary) : AnyShapeStyle(.clear),
                        in: ConcentricRectangle())

            UserCard()
        }
        .padding(.horizontal, 10)
        .padding(.bottom, 10)
        .containerShape(.rect(cornerRadius: 10))
    }
}

/// Riga di un preventivo aperto di recente: icona dello stato e titolo.
private struct RecentQuoteRow: View {
    let quote: QuoteSummary

    var body: some View {
        Label {
            Text(quote.title)
                .lineLimit(1)
                .truncationMode(.tail)
        } icon: {
            Image(systemName: "doc.text")
                .foregroundStyle(quote.status.color)
        }
        .help("\(quote.code) · \(quote.title)")
    }
}

/// Utente in fondo alla barra laterale: avatar, nome, ruolo; il clic apre il menu.
private struct UserCard: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Menu {
            Button("Profilo", systemImage: "person.crop.circle") {}
            Button("Impostazioni…", systemImage: "gearshape") {}
                .keyboardShortcut(",")
            Divider()
            Menu("Aspetto", systemImage: "circle.lefthalf.filled") {
                Button("Automatico") {}
                Button("Chiaro") {}
                Button("Scuro") {}
            }
            Divider()
            Button("Esci", systemImage: "rectangle.portrait.and.arrow.right", role: .destructive) {}
        } label: {
            HStack(spacing: 10) {
                Text(initials)
                    .font(.df(size: 12, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 30, height: 30)
                    .background(Color.accentColor.gradient, in: Circle())
                VStack(alignment: .leading, spacing: 1) {
                    Text(model.userName)
                        .font(.df(.body).weight(.semibold))
                        .lineLimit(1)
                    Text(model.userRole)
                        .font(.df(.caption))
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(8)
            .contentShape(.rect)
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .background(.fill.quinary, in: ConcentricRectangle())
    }

    private var initials: String {
        model.userName.split(separator: " ").prefix(2).compactMap(\.first).map(String.init).joined()
    }
}
