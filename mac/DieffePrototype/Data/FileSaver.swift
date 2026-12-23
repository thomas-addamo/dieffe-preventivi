import AppKit

/// «Salva con nome…» per un documento già pronto.
@MainActor
enum FileSaver {
    /// `true` se è stato salvato.
    static func save(_ file: URL, name: String? = nil) -> Bool {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = name ?? file.lastPathComponent
        guard panel.runModal() == .OK, let target = panel.url else { return false }
        do {
            try Data(contentsOf: file).write(to: target)
            return true
        } catch {
            Account.shared.notice = "Non riesco a salvare il file qui."
            return false
        }
    }
}
