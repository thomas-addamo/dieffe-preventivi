import SwiftUI
import UniformTypeIdentifiers

// MARK: - Dati azienda

struct CompanyPage: View {
    @Binding var company: CompanySettings
    @State private var isPicking = false
    @State private var logoError: String?

    var body: some View {
        SettingsForm {
            Section {
                LabeledContent {
                    HStack(spacing: 10) {
                        if company.logo != nil { Button("Togli") { company.logo = nil }.buttonStyle(.glass) }
                        Button(company.logo == nil ? "Scegli…" : "Cambia…") { isPicking = true }.buttonStyle(.glass)
                    }
                } label: {
                    HStack(spacing: 14) {
                        Group {
                            if let image = company.logo.flatMap(NSImage.init(data:)) {
                                Image(nsImage: image).resizable().scaledToFit().padding(6)
                            } else {
                                Image(systemName: "photo").font(.system(size: 20)).foregroundStyle(.tertiary)
                            }
                        }
                        .frame(width: 96, height: 60)
                        .background(.white.opacity(company.logo == nil ? 0 : 1), in: .rect(cornerRadius: 12))
                        .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(Theme.hairline, lineWidth: 1) }
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Logo")
                            Text(logoError ?? "PNG, JPG, WEBP o SVG, fino a 2 MB")
                                .font(.df(.caption2))
                                .foregroundStyle(logoError == nil ? AnyShapeStyle(.secondary) : AnyShapeStyle(.red))
                        }
                    }
                }
                .padding(.vertical, 4)
            }
            Section {
                field("Ragione sociale", $company.name, error: company.nameError)
                field("P.IVA", $company.vatNumber)
                field("Telefono", $company.phone)
                field("Email", $company.email, error: company.emailError)
                field("Sito web", $company.website)
                field("Indirizzo", $company.address)
            } footer: {
                SettingsNote("Questi dati appaiono nell'intestazione di tutti i preventivi.")
            }
        }
        .fileImporter(isPresented: $isPicking, allowedContentTypes: [.png, .jpeg, .webP, .svg]) { result in
            guard let url = try? result.get() else { return }
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            guard let data = try? Data(contentsOf: url), NSImage(data: data) != nil else { return logoError = "Questa immagine non si apre" }
            guard data.count <= 2 * 1024 * 1024 else { return logoError = "L'immagine supera i 2 MB" }
            logoError = nil
            company.logo = data
        }
    }

    private func field(_ title: String, _ text: Binding<String>, error: String? = nil) -> some View {
        VStack(alignment: .trailing, spacing: 3) {
            TextField(title, text: text)
            if let error { Text(error).font(.df(.caption2)).foregroundStyle(.red) }
        }
    }
}

// MARK: - Preventivi

struct QuoteDefaultsPage: View {
    @Binding var company: CompanySettings

    private var rates: [Double] { Set(QuoteOptions.vatRates.map(\.0) + [company.vatRate]).sorted() }

    var body: some View {
        SettingsForm {
            Section {
                Picker("IVA", selection: $company.vatRate) {
                    ForEach(rates, id: \.self) { Text("\(SheetNumber.text($0))%").tag($0) }
                }
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Condizioni di pagamento")
                        Spacer()
                        Menu("Scegli") {
                            ForEach(QuoteOptions.paymentTerms, id: \.self) { terms in Button(terms) { company.paymentTerms = terms } }
                        }
                        .fixedSize()
                    }
                    box("Condizioni di pagamento", $company.paymentTerms)
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text("Note")
                    box("Note", $company.notes)
                }
            } header: {
                Text("Valori di partenza")
            } footer: {
                SettingsNote("Si trovano già scritti in ogni preventivo nuovo. Quelli esistenti non cambiano.")
            }
            Section {
                Picker("Modello", selection: $company.template) {
                    ForEach(CompanySettings.Template.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)
                ColorPicker("Colore principale", selection: color(\.primaryColor), supportsOpacity: false)
                ColorPicker("Colore d'accento", selection: color(\.accentColor), supportsOpacity: false)
                if company.primaryColor != CompanySettings().primaryColor || company.accentColor != CompanySettings().accentColor {
                    Button("Torna ai colori di partenza") {
                        company.primaryColor = CompanySettings().primaryColor
                        company.accentColor = CompanySettings().accentColor
                    }
                    .buttonStyle(.link)
                }
            } header: {
                Text("Aspetto del PDF")
            }
        }
    }

    private func box(_ title: String, _ text: Binding<String>) -> some View {
        TextField(title, text: text, axis: .vertical)
            .labelsHidden()
            .textFieldStyle(.plain)
            .multilineTextAlignment(.leading)
            .lineLimit(2...6)
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(.primary.opacity(0.045), in: .rect(cornerRadius: 12))
    }

    private func color(_ path: WritableKeyPath<CompanySettings, String>) -> Binding<Color> {
        Binding { Color(css: company[keyPath: path]) } set: { company[keyPath: path] = $0.css }
    }
}

extension Color {
    /// «#1E40AF», come nel database.
    init(css: String) { self.init(hex: UInt32(css.drop { $0 == "#" }, radix: 16) ?? 0) }

    var css: String {
        guard let color = NSColor(self).usingColorSpace(.sRGB) else { return "#000000" }
        func byte(_ value: CGFloat) -> Int { Int((min(max(value, 0), 1) * 255).rounded()) }
        return String(format: "#%02X%02X%02X", byte(color.redComponent), byte(color.greenComponent), byte(color.blueComponent))
    }
}

// MARK: - Email

struct EmailPage: View {
    @Binding var company: CompanySettings

    var body: some View {
        SettingsForm {
            Section {
                TextField("Mittente", text: $company.senderEmail, prompt: Text("preventivi@tuodominio.it"))
                if let error = company.senderError { Text(error).font(.df(.caption2)).foregroundStyle(.red) }
            } footer: {
                SettingsNote("L'indirizzo da cui partono i preventivi. Il dominio deve essere verificato su Resend, il servizio che spedisce le email.")
            }
        }
    }
}

// MARK: - Numerazione

struct NumberingPage: View {
    @Binding var company: CompanySettings
    let say: (String) -> Void
    @State private var isResetting = false
    private let store = DataStore.shared

    var body: some View {
        SettingsForm {
            Section {
                TextField("Prefisso", text: Binding { company.prefix } set: { text in
                    company.prefix = String(text.uppercased().filter { $0.isASCII && ($0.isLetter || $0.isNumber) }.prefix(6))
                })
                LabeledContent("Prossimo preventivo") {
                    Text(verbatim: preview).font(.system(size: 13, weight: .medium, design: .monospaced))
                }
            } footer: {
                SettingsNote("Fino a 6 lettere o numeri. I codici già dati non cambiano.")
            }
            Section {
                LabeledContent {
                    Button("Azzera…") { isResetting = true }.buttonStyle(.glass).foregroundStyle(.red)
                } label: {
                    Text("Contatore di quest'anno")
                    Text("Il conto riparte da 1; i numeri già usati si saltano.").font(.df(.caption2))
                }
            }
        }
        .sheet(isPresented: $isResetting) {
            ResetCounterSheet {
                guard store.allowsWriting() else { return }
                store.resetCounter()
                say("Contatore azzerato: il prossimo è \(store.quoteCode(store.nextQuoteNumber))")
            }
        }
    }

    private var preview: String {
        let code = store.quoteCode(store.nextQuoteNumber)
        guard let dash = code.firstIndex(of: "-") else { return code }
        return (company.prefix.isEmpty ? "PREV" : company.prefix) + code[dash...]
    }
}

private struct ResetCounterSheet: View {
    @Environment(\.dismiss) private var dismiss
    let reset: () -> Void
    @State private var text = ""
    @State private var tried = false

    var body: some View {
        SheetFrame(title: "Azzerare il contatore?",
                   subtitle: "La numerazione di quest'anno riparte da 1. Un numero già usato non viene dato due volte.",
                   action: "Azzera", submit: {
                       tried = true
                       guard text.trimmingCharacters(in: .whitespaces).uppercased() == "RESET" else { return }
                       reset()
                       dismiss()
                   }) {
            SheetField(title: "Per confermare scrivi RESET", text: $text, prompt: "RESET", error: tried ? "Scrivi RESET, tutto intero" : nil, takesFocus: true)
        } extra: {}
        .frame(width: 420)
        .onChange(of: text) { tried = false }
    }
}

// MARK: - Team e assistente

struct TeamPage: View {
    @Binding var company: CompanySettings

    var body: some View {
        SettingsForm {
            Section {
                Toggle("Quando un cliente accetta un preventivo", isOn: $company.notifiesOnAccept)
                Toggle("Quando un cliente rifiuta un preventivo", isOn: $company.notifiesOnReject)
            } header: {
                Text("Avvisa tutto il team")
            } footer: {
                SettingsNote("Chi ha creato il preventivo riceve comunque la notifica.")
            }
            Section {
                Toggle(isOn: $company.isAIEnabled) {
                    Text("Assistente attivo per tutto il team")
                    Text("Spento, sparisce dai preventivi di tutti.").font(.df(.caption2))
                }
            } header: {
                Text("Assistente")
            }
        }
    }
}
