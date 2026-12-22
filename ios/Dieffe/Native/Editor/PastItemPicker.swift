import SwiftUI

/// «Dai preventivi passati»: si cerca una voce già scritta e la si riusa.
struct PastItemPicker: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let onPick: (QuoteItem) -> Void
    @State private var search = ""

    var body: some View {
        NavigationStack {
            Group {
                if let items = model.pastItems.items {
                    let words = PastItem.words(search)
                    let found = words.isEmpty ? items : items.filter { $0.matches(words) }
                    List(found) { item in
                        Button {
                            onPick(item.asQuoteItem)
                            dismiss()
                        } label: {
                            row(item)
                        }
                        .tint(.primary)
                    }
                    .overlay {
                        if items.isEmpty {
                            ContentUnavailableView("Ancora nessuna voce", systemImage: "clock.arrow.circlepath",
                                                   description: Text("Qui trovi le voci dei preventivi che scrivi."))
                        } else if found.isEmpty {
                            ContentUnavailableView.search(text: search)
                        }
                    }
                } else {
                    LoadingOrError(error: model.pastItems.error) { await model.pastItems.load() }
                }
            }
            .dieffeInlineTitle("Dai preventivi passati")
            .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always),
                        prompt: "Lavorazione, cliente o codice")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annulla", systemImage: "xmark") { dismiss() }
                }
            }
        }
        .task { await model.pastItems.load() }
    }

    private func row(_ item: PastItem) -> some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(item.text)
                    .font(.df(.subheadline))
                    .lineLimit(3)
                Text(item.origin)
                    .font(.df(.caption))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 6)
            VStack(alignment: .trailing, spacing: 2) {
                Text(Format.currency(item.unitPrice))
                    .font(.df(.subheadline).weight(.semibold))
                    .monospacedDigit()
                Text("/ \(item.unitOfMeasure)")
                    .font(.df(.caption2))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 1)
    }
}
