import SwiftUI

/// Подсказка не меняет заявку: решение остаётся за человеком, способ получения подсказки раскрыт.
struct CargoSuggestionLabel: View {
    let suggestion: CargoSuggestion

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(InterfaceText.value(suggestion.category.titleKey),
                  systemImage: suggestion.category == .dangerous ? "exclamationmark.triangle" : "lightbulb")
                .font(.subheadline.weight(.semibold))
            Text(InterfaceText.value(suggestion.category.hintKey))
            Text(InterfaceText.value("Автоматическая подсказка по ключевым словам. Проверьте перед отправкой."))
                .foregroundStyle(.secondary)
        }
        .font(.footnote)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("freight.draft.categorySuggestion")
    }
}
