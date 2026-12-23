import SwiftUI

// I pezzi in comune tra le pagine di Amministrazione.

struct UserAvatar: View {
    @Environment(\.colorScheme) private var scheme
    let user: UserRecord?
    var size: CGFloat = 38

    var body: some View {
        let ink = user?.isDisabled != false ? Color.secondary : scheme == .dark ? Color(hex: 0x9DB8FF) : .accentColor
        Group {
            if let user { Text(user.initials) } else { Image(systemName: "gearshape") }
        }
        .font(.system(size: size * 0.37, weight: .semibold))
        .foregroundStyle(ink)
        .frame(width: size, height: size)
        .background(ink.opacity(scheme == .dark ? 0.18 : 0.12), in: .circle)
        .accessibilityHidden(true)
    }
}

/// Un valore in colonna, con il suo nome sopra (come nel Cestino).
struct RowColumn: View {
    let title: String
    let value: String
    var symbol: String?
    var isMono = false

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title).font(.df(.footnote)).foregroundStyle(.secondary)
            HStack(spacing: 5) {
                if let symbol { Image(systemName: symbol).font(.system(size: 11.5)).foregroundStyle(.secondary).frame(width: 18).accessibilityHidden(true) }
                Text(value)
                    .font(isMono ? .system(size: 12.5, weight: .medium, design: .monospaced) : .df(.callout).weight(.medium))
                    .monospacedDigit()
            }
            .lineLimit(1)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Frecce, Invio, Esc e ⌫ in un elenco dove si evidenzia una riga alla volta.
struct SingleListKeyboard: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Binding var selected: String?
    let order: [String]
    let scroll: ScrollViewProxy
    var open: (String) -> Void = { _ in }
    var delete: ((String) -> Void)?

    func body(content: Content) -> some View {
        content
            .onKeyPress(.upArrow, phases: [.down, .repeat]) { _ in move(-1) }
            .onKeyPress(.downArrow, phases: [.down, .repeat]) { _ in move(1) }
            .onKeyPress(.return) {
                guard let selected else { return .ignored }
                open(selected)
                return .handled
            }
            .onKeyPress(.escape) {
                guard selected != nil else { return .ignored }
                withAnimation(Motion.snappy) { selected = nil }
                return .handled
            }
            .onKeyPress(keys: [.delete, .deleteForward, "\u{7F}"]) { _ in
                guard let selected, let delete else { return .ignored }
                delete(selected)
                return .handled
            }
            .onChange(of: order) { _, order in if let id = selected, !order.contains(id) { selected = nil } }
    }

    private func move(_ step: Int) -> KeyPress.Result {
        guard !order.isEmpty else { return .ignored }
        let current = selected.flatMap(order.firstIndex)
        let id = order[current.map { min(max($0 + step, 0), order.count - 1) } ?? (step > 0 ? 0 : order.count - 1)]
        withAnimation(Motion.resolve(Motion.snappy, reduceMotion: reduceMotion)) {
            selected = id
            scroll.scrollTo(id)
        }
        return .handled
    }
}

/// In fondo a ogni pagina mentre si guarda l'app con gli occhi di un altro.
struct ViewingAsBar: View {
    @Environment(AppModel.self) private var model
    let user: UserRecord

    var body: some View {
        HStack(spacing: 14) {
            Label {
                Text("Stai vedendo l'app come **\(user.name)** (\(user.role.label))")
            } icon: {
                Image(systemName: "eye.fill").foregroundStyle(Theme.extraInk)
            }
            .lineLimit(1)
            Button("Torna al tuo account") { model.stopViewing() }
                .buttonStyle(.glassProminent)
                .fixedSize()
        }
        .font(.df(.callout))
        .padding(.leading, 18)
        .padding(.trailing, 6)
        .padding(.vertical, 6)
        .glassEffect(.regular.tint(.orange.opacity(0.22)), in: .capsule)
        .padding(.vertical, 10)
    }
}
