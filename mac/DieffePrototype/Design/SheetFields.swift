import SwiftUI

// I campi dei fogli (stesso aspetto del foglio del cliente).

/// Etichetta sopra, contenuto, e sotto un suggerimento o un errore.
struct FieldGroup<Content: View>: View {
    let title: String
    var hint: String?
    var error: String?
    @Environment(\.compactText) private var compactText
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.df(compactText ? .caption2 : .footnote).weight(.medium)).foregroundStyle(.secondary)
            content
            if let error {
                Label(error, systemImage: "exclamationmark.circle.fill").font(.df(.footnote)).foregroundStyle(.red)
            } else if let hint {
                Text(hint).font(.df(.footnote)).foregroundStyle(Color.accentColor)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct SheetField: View {
    let title: String
    @Binding var text: String
    var prompt = ""
    var hint: String?
    var error: String?
    var lines: ClosedRange<Int>?
    var takesFocus = false
    @Environment(\.compactText) private var compactText
    @FocusState private var focused: Bool

    var body: some View {
        FieldGroup(title: title, hint: hint, error: error) {
            TextField(title, text: $text, prompt: Text(prompt), axis: lines == nil ? .horizontal : .vertical)
                .labelsHidden()
                .textFieldStyle(.plain)
                .lineLimit(lines ?? 1...1)
                .font(.df(compactText ? .footnote : .body))
                .focused($focused)
                .padding(.horizontal, 12)
                .padding(.vertical, lines == nil ? 0 : 9)
                .frame(height: lines == nil ? 36 : nil)
                .modifier(FieldShape(isFocused: focused, hasError: error != nil))
                .contentShape(.rect)
                .onTapGesture { focused = true }
        }
        .animation(Motion.snappy, value: focused)
        .task {
            guard takesFocus else { return }
            // Mentre il foglio entra il campo non accetta ancora il cursore.
            try? await Task.sleep(for: .milliseconds(120))
            focused = true
        }
    }
}

/// Una data che può mancare: «Scegli…» finché non c'è, poi il selettore del Mac.
struct SheetDate: View {
    let title: String
    @Binding var day: Int?
    var from: Int?
    var proposed: Int
    var canClear = true
    var empty = "Scegli…"

    var body: some View {
        FieldGroup(title: title) {
            HStack(spacing: 6) {
                if let current = day {
                    let picked = Binding { Day.date(current) } set: { day = Day.of($0) }
                    Group {
                        if let from {
                            DatePicker(title, selection: picked, in: Day.date(from)..., displayedComponents: .date)
                        } else {
                            DatePicker(title, selection: picked, displayedComponents: .date)
                        }
                    }
                    .labelsHidden()
                    .datePickerStyle(.compact)
                    .environment(\.locale, Locale(identifier: "it_IT"))
                    Spacer(minLength: 0)
                    if canClear {
                        Button("Togli la data", systemImage: "xmark.circle.fill") { day = nil }
                            .buttonStyle(RowIconButtonStyle())
                            .help("Togli la data")
                    }
                } else {
                    Button(empty) { day = proposed }.buttonStyle(.link)
                    Spacer(minLength: 0)
                }
            }
            .font(.df(.body))
            .padding(.leading, 12)
            .padding(.trailing, 6)
            .frame(height: 36)
            .modifier(FieldShape(isFocused: false, hasError: false))
        }
    }
}

/// Un'azione di un foglio che aspetta il server: rotella, e l'errore se non riesce.
@Observable
@MainActor
final class SheetWork {
    private(set) var isBusy = false
    private(set) var problem: String?

    func run(_ work: @escaping @MainActor () async throws -> Void) {
        guard !isBusy else { return }
        withAnimation(Motion.smooth) {
            isBusy = true
            problem = nil
        }
        Task {
            var problem: String?
            do { try await work() } catch is CancellationError {
                // Non si può scrivere: il motivo si legge qui, non dietro il foglio.
                problem = Account.shared.notice
                Account.shared.notice = nil
            } catch { problem = error.localizedDescription }
            withAnimation(Motion.smooth) {
                self.problem = problem
                isBusy = false
            }
        }
    }
}

/// Titolo del foglio, contenuto, e in fondo Annulla e l'azione.
struct SheetFrame<Content: View, Extra: View>: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    var subtitle: String?
    /// Per le azioni che aspettano il server.
    var work: SheetWork?
    let action: String
    let submit: () -> Void
    @ViewBuilder var content: Content
    @ViewBuilder var extra: Extra

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.dfSerif(size: 24)).accessibilityAddTraits(.isHeader)
                if let subtitle {
                    Text(subtitle)
                        .font(.df(.callout))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            content
            if let problem = work?.problem {
                Label(problem, systemImage: "exclamationmark.circle.fill")
                    .font(.df(.callout))
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
                    .transition(.opacity)
            }
            HStack(spacing: 10) {
                extra
                Spacer()
                if work?.isBusy == true { ProgressView().controlSize(.small).transition(.opacity) }
                Button("Annulla", role: .cancel) { dismiss() }
                    .buttonStyle(.glass)
                    .keyboardShortcut(.cancelAction)
                Button(action, action: submit)
                    .buttonStyle(.glassProminent)
                    .keyboardShortcut(.defaultAction)
                    .disabled(work?.isBusy == true)
            }
            .controlSize(.large)
            .padding(.top, 4)
        }
        .padding(24)
        .buttonBorderShape(.capsule)
    }
}

/// Numeri scritti all'italiana: «1.500», «62,50».
enum SheetNumber {
    static func parse(_ text: String) -> Double? {
        let clean = text.trimmingCharacters(in: .whitespaces)
        guard !clean.isEmpty else { return nil }
        return Double(clean.contains(",") || clean.wholeMatch(of: /\d{1,3}(\.\d{3})+/) != nil
            ? clean.replacing(".", with: "").replacing(",", with: ".") : clean)
    }

    static func text(_ value: Double?) -> String {
        value?.formatted(.number.grouping(.never).precision(.fractionLength(0...2)).locale(Format.numbers)) ?? ""
    }
}
