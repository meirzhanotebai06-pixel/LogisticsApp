import Foundation

// ЛЗ 12: замер baseline на наборах evals/. Запуск из корня репозитория:
// swiftc LogisticsApp/Models/CargoClassifier.swift Tests/CargoClassifier/main.swift -o /tmp/cc && /tmp/cc
struct Row: Decodable { let id: Int; let text: String; let label: Int }

struct SetResult: Encodable {
    let name: String
    let examples: Int
    let correct: Int
    let abstained: Int
    let accuracy: Double
    let macro_f1: Double
    let per_class_f1: [String: Double]
    let errors: [Int]
}

func evaluate(_ path: String) throws -> SetResult {
    let rows = try String(contentsOfFile: path, encoding: .utf8).split(separator: "\n").map {
        try JSONDecoder().decode(Row.self, from: Data($0.utf8))
    }
    let predictions = rows.map { CargoClassifier.classify($0.text)?.category.rawValue ?? 0 }
    let pairs = Array(zip(rows.map(\.label), predictions))
    let correct = pairs.filter { $0.0 == $0.1 }.count
    var f1: [String: Double] = [:]
    for c in CargoCategory.allCases.map(\.rawValue) {
        let tp = pairs.filter { $0.0 == c && $0.1 == c }.count
        let fp = pairs.filter { $0.0 != c && $0.1 == c }.count
        let fn = pairs.filter { $0.0 == c && $0.1 != c }.count
        f1[String(c)] = tp == 0 ? 0 : Double(2 * tp) / Double(2 * tp + fp + fn)
    }
    return SetResult(name: path, examples: rows.count, correct: correct,
                     abstained: predictions.filter { $0 == 0 }.count,
                     accuracy: Double(correct) / Double(rows.count),
                     macro_f1: f1.values.reduce(0, +) / Double(f1.count), per_class_f1: f1,
                     errors: zip(rows, predictions).filter { $0.0.label != $0.1 }.map { $0.0.id })
}

let results = try ["evals/dataset.jsonl", "evals/holdout.jsonl"].map(evaluate)
let encoder = JSONEncoder()
encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
try encoder.encode(results).write(to: URL(fileURLWithPath: "evals/results-baseline.json"))
for r in results {
    print("\(r.name): accuracy \(String(format: "%.3f", r.accuracy)), macro F1 \(String(format: "%.3f", r.macro_f1)), abstained \(r.abstained), errors \(r.errors)")
}
// Критерий приёмки ЛЗ 12 на основном наборе (регрессионный quality gate).
precondition(results[0].macro_f1 >= 0.8, "Baseline macro F1 on the main set dropped below 0.8")
precondition(CargoClassifier.classify("") == nil, "Empty text must not produce a suggestion")
print("cargo classifier checks passed")
