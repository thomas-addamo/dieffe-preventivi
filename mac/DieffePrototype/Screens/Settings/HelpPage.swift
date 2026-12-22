import SwiftUI

enum HelpTab: String, CaseIterable, Identifiable {
    case assistant, admin
    var id: String { rawValue }
    var title: String { self == .assistant ? "Chiedi all'assistente" : "Scrivi all'amministratore" }
}

struct HelpMessage: Identifiable, Equatable {
    let id = UUID()
    let text: String
    let isUser: Bool
}

/// «Aiuto», come oggi (`HelpDialog.tsx`): si chiede come si usa l'app, o si scrive
/// all'amministratore. In una finestra sua si leggono i passi mentre si fanno.
struct HelpPage: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Bindable private var state = SettingsState.shared
    let user: UserRecord
    let say: (String) -> Void

    private var isAIOn: Bool { DataStore.shared.company.isAIEnabled }

    var body: some View {
        let tab = isAIOn ? state.helpTab : .admin
        Group {
            switch tab {
            case .assistant: HelpChat()
            case .admin: AdminMessageForm(user: user, say: say)
            }
        }
        .transition(.opacity)
        .background(Theme.pageFill)
        .safeAreaBar(edge: .top, spacing: 0) {
            if isAIOn {
                GlassTabs(items: HelpTab.allCases, selection: tab, title: \.title, label: "Aiuto", help: { $0.title }) { new in
                    withAnimation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion)) { state.helpTab = new }
                }
                .frame(maxWidth: 400)
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
            }
        }
    }
}

// MARK: - Assistente

private struct HelpChat: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let state = SettingsState.shared
    @State private var draft = ""
    @State private var isThinking = false
    @FocusState private var focused: Bool

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if state.helpChat.isEmpty { welcome } else { conversation }
                    Color.clear.frame(height: 1).id("end")
                }
                .padding(.horizontal, 24)
                .padding(.top, 14)
                .frame(maxWidth: 540, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            .onAppear { if !state.helpChat.isEmpty { proxy.scrollTo("end") } }
            .onChange(of: state.helpChat) { animate { proxy.scrollTo("end", anchor: .bottom) } }
        }
        .safeAreaBar(edge: .bottom) {
            ChatInput(prompt: "Come faccio a…", text: $draft, focused: $focused, isBusy: isThinking, send: ask)
                .frame(maxWidth: 540)
        }
        .task {
            try? await Task.sleep(for: .milliseconds(150))
            focused = true
        }
    }

    private var welcome: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 10) {
                AssistantOrb(size: 28)
                Text("Come posso aiutarti?").font(.df(.headline))
                Text("Chiedi come si fa una cosa nell'app.").font(.df(.footnote)).foregroundStyle(.secondary)
            }
            VStack(alignment: .leading, spacing: 7) {
                Text("Prova a chiedere").font(.df(.caption2)).foregroundStyle(.secondary)
                ForEach(HelpAnswers.questions, id: \.self) { question in QuestionButton(text: question) { ask(question) } }
            }
        }
        .transition(.opacity)
    }

    @ViewBuilder
    private var conversation: some View {
        HStack {
            Spacer()
            Button("Nuova conversazione", systemImage: "square.and.pencil") { animate { state.helpChat = [] } }
                .buttonStyle(RowIconButtonStyle())
                .help("Nuova conversazione")
                .disabled(isThinking)
        }
        .padding(.bottom, -8)
        ForEach(state.helpChat) { message in
            Group {
                if message.isUser { UserMessage(text: message.text) } else { AssistantMessage(text: message.text) }
            }
            .transition(.opacity.combined(with: .offset(y: 8)))
        }
        if isThinking {
            HStack(spacing: 8) {
                AssistantOrb(size: 18)
                Text("L'assistente sta scrivendo…").font(.df(.footnote)).foregroundStyle(.secondary)
            }
            .transition(.opacity)
        }
    }

    private func animate(_ change: () -> Void) {
        withAnimation(Motion.resolve(Motion.smooth, reduceMotion: reduceMotion), change)
    }

    private func ask(_ text: String) {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !isThinking else { return }
        draft = ""
        focused = true
        animate {
            state.helpChat.append(HelpMessage(text: text, isUser: true))
            isThinking = true
        }
        Task {
            var answer = HelpAnswers.answer(to: text)
            if DataStore.shared.isLive {
                do { answer = try await Assistant.help(state.helpChat.map { ChatMessage(text: $0.text, isUser: $0.isUser) }) } catch {
                    answer = "Non riesco a rispondere: \(error.localizedDescription)"
                }
            } else {
                try? await Task.sleep(for: .seconds(1))
            }
            animate {
                isThinking = false
                state.helpChat.append(HelpMessage(text: answer, isUser: false))
            }
        }
    }
}

/// Domande suggerite, e le risposte pronte della dimostrazione.
private enum HelpAnswers {
    static let questions = [
        "Come creo un lavoro extra?",
        "Come mando il preventivo al cliente da firmare?",
        "Come ritrovo una voce già scritta?",
        "Come preparo una lettera per i condòmini?",
    ]

    private static let answers: [(words: [String], text: String)] = [
        (["extra"], "1. Apri la pagina Lavori extra e premi «Nuovo lavoro extra».\n2. Scegli il preventivo a cui collegarlo.\n3. Compilalo come un preventivo normale: ha il suo importo e un codice che finisce con E1, E2…"),
        (["firm", "mando", "inviar", "condivid", "link"], "1. Apri il preventivo e premi Condividi.\n2. Attiva il link per il cliente, con un codice di accesso se vuoi.\n3. Il cliente lo apre, lo accetta e firma. Tu ricevi una notifica nella campanella."),
        (["ritrov", "gia scritt", "voce", "passat"], "Nell'editor premi «Dai preventivi passati» sotto una sezione (o ⌘L) e scrivi una lavorazione, un cliente o un codice: scegli la voce e arriva con unità e prezzo. Le voci simili compaiono anche da sole mentre scrivi."),
        (["letter", "condomin", "comunicazion"], "1. Apri Comunicazioni e premi «Nuova comunicazione».\n2. Aggiungi i destinatari e l'oggetto, poi scrivi il testo.\n3. Dall'anteprima salvi il PDF su carta intestata. Le lettere salvate restano nell'Archivio."),
        (["duplic", "copia"], "Tasto destro sul preventivo, poi «Duplica…». Scegli se la copia è per lo stesso cliente o per un altro: nasce una bozza con un nuovo codice."),
        (["import", "file", "word", "excel"], "Nella pagina Preventivi premi il tasto «Importa da file» accanto a «Nuovo preventivo», oppure ⌘O. Trascina il documento, controlla cosa ha letto l'assistente e crea il preventivo."),
        (["password"], "Apri Impostazioni, Profilo, e premi «Cambia password…». Verrai scollegato dagli altri dispositivi."),
        (["nuovo preventivo", "creo un preventivo", "creare un preventivo"], "Premi «Nuovo preventivo» oppure ⌘N. Bastano titolo e cliente: il resto si compila nell'editor, che si salva da solo."),
    ]

    static func answer(to question: String) -> String {
        let text = PlainText.make(question)
        return answers.first { $0.words.contains { text.contains($0) } }?.text
            ?? "Nella dimostrazione so rispondere solo a qualche domanda: con i tuoi dati risponde l'assistente vero. Intanto puoi scrivere all'amministratore dalla linguetta qui sopra."
    }
}

// MARK: - Amministratore

private struct AdminMessageForm: View {
    private enum Topic: String, CaseIterable, Identifiable {
        case problem = "Problema", question = "Domanda", feature = "Nuova funzione", other = "Altro"
        var id: String { rawValue }
        var subject: String { self == .other ? "Richiesta" : rawValue }
        /// Come lo chiama il server.
        var key: String {
            switch self {
            case .problem: "problema"
            case .question: "domanda"
            case .feature: "funzione"
            case .other: "altro"
            }
        }
    }

    private static let limit = 1500
    private let state = SettingsState.shared
    let user: UserRecord
    let say: (String) -> Void
    @State private var topic = Topic.question
    @State private var message = ""
    @State private var tried = false
    @State private var isSending = false

    private var clean: String { message.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var error: String? {
        clean.count < 5 ? "Scrivi qualche parola in più" : clean.count > Self.limit ? "Al massimo \(Self.limit) caratteri" : nil
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                FieldGroup(title: "Argomento") {
                    Picker("Argomento", selection: $topic) { ForEach(Topic.allCases) { Text($0.rawValue).tag($0) } }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                }
                SheetField(title: "Messaggio", text: $message, prompt: "Descrivi il problema o la richiesta…",
                           error: tried ? error : nil, lines: 6...14, takesFocus: true)
                HStack(alignment: .firstTextBaseline, spacing: 16) {
                    Text("L'amministratore lo riceve come notifica\(state.helpFrom.map { ", con la pagina in cui ti trovi: \($0.title)" } ?? "").")
                        .font(.df(.caption2))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    Button("Invia", systemImage: "paperplane", action: send).buttonStyle(.glassProminent).disabled(isSending)
                }
            }
            .padding(24)
            .frame(maxWidth: 540)
            .frame(maxWidth: .infinity)
        }
    }

    /// Come `POST /api/support`: una notifica a ogni amministratore.
    private func send() {
        tried = true
        guard error == nil else { return }
        let store = DataStore.shared
        if store.isLive {
            isSending = true
            Task {
                await Account.reporting {
                    guard store.allowsWriting() else { return }
                    var json: JSON = ["topic": topic.key, "message": clean]
                    if let page = state.helpFrom?.link { json["page"] = page }
                    try await Server.shared.send("POST", "/api/support", json)
                    sent()
                }
                isSending = false
            }
            return
        }
        for admin in store.activeUsers where admin.role == .admin {
            store.notifications.insert(NotificationRecord(userID: admin.id, kind: .support, title: "\(topic.subject) da \(user.name)",
                                                          body: clean, link: state.helpFrom?.link ?? ""), at: 0)
        }
        sent()
    }

    private func sent() {
        message = ""
        tried = false
        say("Richiesta inviata all'amministratore")
    }
}

extension AppModel {
    /// La pagina aperta, da allegare a una richiesta d'aiuto.
    var currentPage: (title: String, link: String)? {
        switch selection {
        case .quote(let id): quote(id).map { ($0.code, "/preventivi/\(id)") }
        case .site(let id): store.siteEntry(id).map { ($0.record.name, "/cantieri/\(id)") }
        case .section(let section): (section.title, "/\(section.path)")
        case nil: nil
        }
    }
}
