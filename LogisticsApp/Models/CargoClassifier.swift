import Foundation

/// ЛЗ 12: baseline-классификатор категории груза без ИИ (правила по ключевым словам).
/// Решение и критерии пересмотра: docs/adr/0003-ai-kategoriya-gruza.md.
/// Тот же код проверяется на evals/*.jsonl (Tests/CargoClassifier), поэтому замер относится к приложению.
enum CargoCategory: Int, CaseIterable, Codable {
    case construction = 1, temperature, dangerous, general, small

    var titleKey: String {
        switch self {
        case .construction: "Строительные материалы"
        case .temperature: "Температурный груз"
        case .dangerous: "Опасный груз"
        case .general: "Обычные промышленные товары"
        case .small: "Малогабаритный груз"
        }
    }

    var hintKey: String {
        switch self {
        case .construction: "Проверьте способ погрузки: часто нужен открытый борт."
        case .temperature: "Укажите температурный режим в комментарии."
        case .dangerous: "Опасный груз требует допуска перевозчика. Укажите класс опасности."
        case .general: "Проверьте число паллет, массу и габариты."
        case .small: "Проверьте, подходит ли малый класс машины."
        }
    }
}

struct CargoSuggestion: Equatable {
    let category: CargoCategory
    let confidence: Double
}

enum CargoClassifier {
    /// Ниже порога подсказка не показывается: лучше не подсказать, чем подсказать неверно.
    static let threshold = 0.6

    private static let keywords: [CargoCategory: [String]] = [
        .dangerous: ["adr", "опасн", "қауіпті", "қышқыл", "кислот", "химия", "химикат", "реагент", "спирт", "еріткіш",
                     "растворител", "хлор", "тұтанатын", "легковоспламен", "карбид"],
        .temperature: ["рефриж", "реф ", "изотерм", "термобудка", "терморежим", "градус", "тоңазытқыш көлігі",
                       "салқындатқыш", "замороз", "охлажд", "вакцин"],
        .construction: ["цемент", "кірпіш", "кирпич", "арматура", "металлопрокат", "қиыршық", "щебень", "песок",
                        "құм ", "құрылыс", "строител", "стройматериал", "манипулятор", "самосвал", "құбыр"],
        .general: ["паллет", "палет", "тент", "фура", "еврофура", "техника", "одежд", "киім", "макарон", "жиһаз", "мебел"],
        .small: ["газель", "sprinter", "экспресс", "шағын", "малогабарит", "небольш"]
    ]

    static func classify(_ text: String) -> CargoSuggestion? {
        let normalized = text.lowercased() + " "
        var scores: [CargoCategory: Int] = [:]
        for (category, words) in keywords {
            let hits = words.filter { normalized.contains($0) }.count
            if hits > 0 { scores[category] = hits }
        }
        // Опасный и температурный груз важнее типа кузова: это ограничения перевозки.
        for priority in [CargoCategory.dangerous, .temperature] where scores[priority] != nil {
            return CargoSuggestion(category: priority, confidence: 0.9)
        }
        if let kg = smallestKilograms(in: normalized), kg < 1500 {
            return CargoSuggestion(category: .small, confidence: 0.8)
        }
        if scores[.small] != nil, !normalized.contains("тонна") {
            return CargoSuggestion(category: .small, confidence: 0.7)
        }
        let ranked = scores.sorted { $0.value == $1.value ? $0.key.rawValue < $1.key.rawValue : $0.value > $1.value }
        guard let best = ranked.first else { return nil }
        let total = ranked.reduce(0) { $0 + $1.value }
        let confidence = Double(best.value) / Double(total)
        return confidence >= threshold ? CargoSuggestion(category: best.key, confidence: confidence) : nil
    }

    private static func smallestKilograms(in text: String) -> Int? {
        guard let regex = try? NSRegularExpression(pattern: "(\\d+)\\s*(кг|kg)") else { return nil }
        let range = NSRange(text.startIndex..., in: text)
        return regex.matches(in: text, range: range).compactMap {
            Range($0.range(at: 1), in: text).flatMap { Int(text[$0]) }
        }.min()
    }
}
