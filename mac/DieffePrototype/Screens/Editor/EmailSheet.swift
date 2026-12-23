import SwiftUI
import WebKit

/// Il preventivo al cliente per email, dalla casella dell'impresa: PDF allegato e link
/// per la firma. Testo, PDF e spedizione sono del server, gli stessi di sempre.
struct EmailSheet: View {
    @Environment(\.dismiss) private var dismiss
    let model: QuoteEditorModel
    let sent: (String) -> Void

    @State private var draft: Draft?
    @State private var problem: String?
    @State private var to = ""
    @State private var copies = ""
    @State private var isHiddenCopy = false
    @State private var subject = ""
    @State private var message = ""
    @State private var attachesPIN = false
    @State private var wantsNewPIN = false
    @State private var days = 30
    @State private var tried = false
    @State private var work = SheetWork()
    @State private var preview: Preview?
    /// Il PIN appena creato, da dire al cliente: si vede solo adesso.
    @State private var pin: String?

    private struct Draft: Decodable, Sendable {
        struct Sender: Decodable, Sendable { let name: String, address: String? }
        struct Person: Decodable, Sendable, Hashable { let name: String, email: String? }
        struct Link: Decodable, Sendable { let active: Bool, expiresAt: String?, days: Int }
        let configured: Bool, from: Sender, subject: String, message: String, to: [Person], contacts: [Person], closed: Bool, link: Link
    }

    private struct Reply: Decodable, Sendable { let recipients: Int, pin: String? }
    private struct Preview: Decodable, Sendable, Identifiable {
        let html: String
        var id: String { html }
    }

    var body: some View {
        Group {
            if let pin { done(pin) } else if let draft { form(draft) } else { waiting }
        }
        .frame(width: 560)
        .task { await load() }
        .sheet(item: $preview) { page in
            VStack(spacing: 0) {
                HStack {
                    Text("Come la vedrà il cliente").font(.df(.headline))
                    Spacer()
                    Button("Chiudi") { preview = nil }.buttonStyle(.glassProminent).keyboardShortcut(.cancelAction)
                }
                .controlSize(.large)
                .padding(14)
                Divider()
                MailPage(html: page.html)
            }
            .frame(width: 720, height: 680)
        }
    }

    private var waiting: some View {
        VStack(spacing: 16) {
            if let problem {
                Text(problem).font(.df(.callout)).foregroundStyle(.secondary).multilineTextAlignment(.center)
                Button("Chiudi") { dismiss() }.buttonStyle(.glass).keyboardShortcut(.cancelAction)
            } else {
                ProgressView()
                Button("Annulla") { dismiss() }.buttonStyle(.glass).keyboardShortcut(.cancelAction)
            }
        }
        .padding(30)
        .frame(maxWidth: .infinity, minHeight: 200)
    }

    private func form(_ draft: Draft) -> some View {
        SheetFrame(title: "Invia per email",
                   subtitle: draft.closed ? "In allegato c'è il PDF di \(model.head.code)." : "In allegato c'è il PDF di \(model.head.code), con il link per vederlo e firmarlo.",
                   work: work, action: "Invia", submit: send) {
            if !draft.configured {
                Label("L'invio non è attivo su questo server: puoi preparare l'email e vederne l'anteprima, ma non parte.", systemImage: "info.circle")
                    .font(.df(.footnote))
                    .foregroundStyle(Theme.extraInk)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(alignment: .bottom, spacing: 8) {
                SheetField(title: "A", text: $to, prompt: "nome@esempio.it, altro@esempio.it", error: tried ? recipientsError : nil)
                people(draft) { to = Self.adding($0, to: to) }
            }
            HStack(alignment: .bottom, spacing: 8) {
                SheetField(title: "In copia (facoltativo)", text: $copies, prompt: "nome@esempio.it")
                Picker("Tipo di copia", selection: $isHiddenCopy) {
                    Text("Visibile").tag(false)
                    Text("Nascosta").tag(true)
                }
                .labelsHidden()
                .fixedSize()
                .frame(height: 36)
                .help("Con «Nascosta» gli altri non vedono chi è in copia")
            }
            SheetField(title: "Oggetto", text: $subject, error: tried && subject.trimmed == nil ? "Scrivi l'oggetto" : nil)
            SheetField(title: "Messaggio", text: $message, error: tried && message.trimmed == nil ? "Scrivi il messaggio" : nil, lines: 5...10)
            if !draft.closed { link(draft.link) }
        } extra: {
            Button("Anteprima", systemImage: "eye", action: showPreview).buttonStyle(.glass).disabled(work.isBusy)
        }
    }

    @ViewBuilder
    private func link(_ link: Draft.Link) -> some View {
        FieldGroup(title: "Codice di accesso al link") {
            VStack(alignment: .leading, spacing: 8) {
                Picker("Codice di accesso", selection: $attachesPIN) {
                    Text("Lo comunico io").tag(false)
                    Text("Scrivilo nell'email").tag(true)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                Group {
                    if link.active {
                        Text(attachesPIN ? "Il link è già attivo: nasce un codice nuovo e quello di prima smette di funzionare."
                             : "Il link è già attivo e il codice resta quello che hai già dato al cliente.")
                        if !attachesPIN { Toggle("Crea un codice nuovo", isOn: $wantsNewPIN) }
                    } else {
                        Stepper("Il link scade dopo \(days) giorni", value: $days, in: 5...365, step: 5).monospacedDigit()
                        if !attachesPIN { Text("Appena inviata ti mostro il codice da dire al cliente.") }
                    }
                }
                .font(.df(.footnote))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder
    private func people(_ draft: Draft, _ add: @escaping (String) -> Void) -> some View {
        if !draft.contacts.isEmpty {
            Menu("Rubrica", systemImage: "person.crop.circle.badge.plus") {
                ForEach(draft.contacts, id: \.self) { person in
                    if let email = person.email { Button("\(person.name) · \(email)") { add(email) } }
                }
            }
            .labelStyle(.iconOnly)
            .menuStyle(.button)
            .buttonStyle(.glass)
            .controlSize(.large)
            .fixedSize()
            .help("Scegli tra i clienti")
        }
    }

    private func done(_ pin: String) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Label("Email inviata", systemImage: "checkmark.circle.fill").font(.df(.headline)).foregroundStyle(.green)
            PINCard(pin: pin)
            HStack {
                Spacer()
                Button("Fatto") { dismiss() }.buttonStyle(.glassProminent).keyboardShortcut(.defaultAction)
            }
            .controlSize(.large)
        }
        .padding(24)
        .transition(.opacity)
    }

    // MARK: Azioni

    private var path: String { "/api/quotes/\(model.head.id)/email" }

    private func load() async {
        guard draft == nil else { return }
        do {
            // Il PDF e l'oggetto devono avere le ultime modifiche.
            try await model.flush()
            let new = try await Server.shared.get(path, as: Draft.self)
            to = new.to.compactMap(\.email).joined(separator: ", ")
            subject = new.subject
            message = new.message
            days = new.link.days
            withAnimation(Motion.smooth) { draft = new }
        } catch { problem = error.localizedDescription }
    }

    private static func addresses(_ text: String) -> [String] {
        text.split(whereSeparator: { ",; \n".contains($0) }).map(String.init)
    }

    private static func adding(_ email: String, to text: String) -> String {
        let list = addresses(text)
        return list.contains(email) ? text : (list + [email]).joined(separator: ", ")
    }

    private var recipientsError: String? {
        let list = Self.addresses(to) + Self.addresses(copies)
        if Self.addresses(to).isEmpty { return "Scrivi a chi mandarla" }
        return list.first { $0.wholeMatch(of: /[^@\s]+@[^@\s]+\.[^@\s]+/) == nil }.map { "«\($0)» non è un indirizzo valido" }
    }

    private var json: JSON {
        ["to": Self.addresses(to), "copies": Self.addresses(copies), "copyMode": isHiddenCopy ? "bcc" : "cc", "subject": subject, "message": message,
         "pinMode": attachesPIN ? "attach" : "personal", "newPin": wantsNewPIN && !attachesPIN, "linkDays": days]
    }

    private var isComplete: Bool {
        tried = true
        return recipientsError == nil && subject.trimmed != nil && message.trimmed != nil
    }

    private func showPreview() {
        guard isComplete else { return }
        work.run { preview = try await Server.shared.send("POST", path + "?preview=1", json, as: Preview.self) }
    }

    private func send() {
        guard isComplete else { return }
        work.run {
            try await model.flush()
            let reply = try await Server.shared.send("POST", path, json, as: Reply.self)
            // Una bozza inviata diventa «Inviato»: stato, link e cantiere si rileggono.
            await model.refresh()
            Task { await DataStore.shared.reloadSites() }
            sent("Email inviata a \(Format.count(reply.recipients, "destinatario", "destinatari"))")
            if let pin = reply.pin { withAnimation(Motion.smooth) { self.pin = pin } } else { dismiss() }
        }
    }
}

/// Il codice di accesso, grande e da copiare.
struct PINCard: View {
    let pin: String
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Codice di accesso").font(.df(.footnote)).foregroundStyle(.secondary)
            HStack {
                Text(pin.count == 6 ? "\(pin.prefix(3)) \(pin.suffix(3))" : pin)
                    .font(.system(size: 26, weight: .semibold, design: .monospaced))
                    .textSelection(.enabled)
                Spacer()
                Button(copied ? "Copiato" : "Copia", systemImage: copied ? "checkmark" : "doc.on.doc") {
                    ClientLinks.copy(pin)
                    withAnimation(Motion.snappy) { copied = true }
                }
                .buttonStyle(.glass)
            }
            Text("Dillo tu al cliente. Per sicurezza si vede solo adesso.")
                .font(.df(.footnote))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .background(.primary.opacity(0.045), in: .rect(cornerRadius: 14))
    }
}

/// L'email com'è, senza script.
private struct MailPage: NSViewRepresentable {
    let html: String

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.defaultWebpagePreferences.allowsContentJavaScript = false
        config.websiteDataStore = .nonPersistent()
        let view = WKWebView(frame: .zero, configuration: config)
        view.loadHTMLString(html, baseURL: nil)
        return view
    }

    func updateNSView(_ view: WKWebView, context: Context) {}
}
