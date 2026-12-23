import SwiftUI

/// Linguette in vetro, basse: la pastiglia scivola su quella scelta.
/// Le usano il pannello dell'editor e la pagina del cantiere.
struct GlassTabs<Item: Hashable>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme
    @Namespace private var glass
    let items: [Item]
    let selection: Item
    let title: (Item) -> String
    let label: String
    var help: (Item) -> String = { _ in "" }
    /// Un pallino arancio: qui c'è qualcosa da fare.
    var needsAttention: (Item) -> Bool = { _ in false }
    let select: (Item) -> Void
    @State private var hovered: Item?

    var body: some View {
        HStack(spacing: 0) {
            ForEach(items, id: \.self) { item in button(item) }
        }
        .padding(3)
        .glassEffect(.regular.interactive(), in: .capsule)
        .animation(Motion.resolve(Motion.snappy, reduceMotion: reduceMotion), value: selection)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
    }

    private func button(_ item: Item) -> some View {
        let isOn = item == selection
        return Button { if !isOn { select(item) } } label: {
            HStack(spacing: 5) {
                Text(title(item))
                if needsAttention(item) { Circle().fill(.orange).frame(width: 6, height: 6) }
            }
            .font(.system(size: 13, weight: isOn ? .semibold : .regular))
            .lineLimit(1)
            // Al buio il blu sul blu si legge male: testo bianco su una pillola più accesa.
            .foregroundStyle(isOn && scheme == .light ? Color.accentColor : .primary)
            .frame(maxWidth: .infinity)
            .frame(height: 24)
            .background {
                if isOn {
                    Capsule().fill(Color.accentColor.opacity(scheme == .light ? 0.16 : 0.55)).matchedGeometryEffect(id: "scelto", in: glass)
                } else if hovered == item {
                    Capsule().fill(.primary.opacity(0.06))
                }
            }
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 ? item : hovered == item ? nil : hovered }
        .help(help(item))
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// Un messaggio breve in basso, in vetro, che sparisce da solo.
private struct Toast: ViewModifier {
    @Binding var text: String?
    let action: ToastAction?

    func body(content: Content) -> some View {
        content.overlay(alignment: .bottom) {
            if let text {
                HStack(spacing: 14) {
                    Text(text)
                    if let action {
                        Button(action.title) {
                            withAnimation(Motion.smooth) { self.text = nil }
                            action.run()
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(Theme.accentInk)
                    }
                }
                    .font(.df(.callout).weight(.medium))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .glassEffect(.regular, in: .capsule)
                    .padding(.bottom, 20)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
                    .task(id: [text, action?.id.uuidString]) {
                        try? await Task.sleep(for: .seconds(action == nil ? 2.6 : 5))
                        guard !Task.isCancelled else { return }
                        withAnimation(Motion.smooth) { self.text = nil }
                    }
            }
        }
    }
}

/// Il tasto di un messaggio breve, per esempio «Annulla».
struct ToastAction: Identifiable {
    let id = UUID()
    let title: String
    let run: () -> Void
}

extension View {
    func toast(_ text: Binding<String?>, action: ToastAction? = nil) -> some View { modifier(Toast(text: text, action: action)) }

    /// Il riquadro degli elenchi: fondo pieno e un bordo sottile.
    func listCard(padding: CGFloat = 4) -> some View {
        self.padding(padding)
            .background(Theme.cardFill, in: .rect(cornerRadius: Theme.cardRadius))
            .overlay { RoundedRectangle(cornerRadius: Theme.cardRadius).strokeBorder(Theme.hairline, lineWidth: 0.5) }
    }
}
