import Foundation

/// ЛЗ 10: feature flags отделяют развёртывание от релиза.
/// Значения по умолчанию задаются в Resources/feature-flags.json; для проверки на устройстве
/// флаг можно переопределить ключом UserDefaults "flag.<имя>". Правила: docs/ops/release-plan.md.
enum FeatureFlag: String, CaseIterable {
    case cargoCategorySuggestion = "cargo_category_suggestion"
    case serviceDiagnostics = "service_diagnostics"

    private static let defaults: [String: Bool] = {
        guard let url = Bundle.main.url(forResource: "feature-flags", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let flags = try? JSONDecoder().decode([String: Bool].self, from: data) else { return [:] }
        return flags
    }()

    /// Неизвестный или непрочитанный флаг выключен: новое поведение не включается случайно.
    var isEnabled: Bool {
        if let override = UserDefaults.standard.object(forKey: "flag.\(rawValue)") as? Bool { return override }
        return Self.defaults[rawValue] ?? false
    }
}
