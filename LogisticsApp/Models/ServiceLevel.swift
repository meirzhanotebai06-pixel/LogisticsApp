import Foundation

/// ЛЗ 8 и 11: SLI/SLO и error budget. Цели совпадают с docs/ops/slo.json (проверяется scripts/pm_check.py).
struct ServiceSample: Codable, Equatable {
    let operation: String
    let succeeded: Bool
    let seconds: Double
}

struct ServiceLevelWindow: Codable, Equatable {
    static let successTarget = 0.995
    static let latencyTargetSeconds = 3.0
    static let capacity = 200

    private(set) var samples: [ServiceSample] = []

    mutating func record(_ sample: ServiceSample) {
        samples.append(sample)
        if samples.count > Self.capacity { samples.removeFirst(samples.count - Self.capacity) }
    }

    var successRate: Double? {
        samples.isEmpty ? nil : Double(samples.filter(\.succeeded).count) / Double(samples.count)
    }

    var latencyP95: Double? {
        guard !samples.isEmpty else { return nil }
        let sorted = samples.map(\.seconds).sorted()
        return sorted[Int((Double(sorted.count) * 0.95).rounded(.up)) - 1]
    }

    /// Доля израсходованного бюджета ошибок: 1.0 — бюджет исчерпан.
    var errorBudgetUsed: Double? {
        successRate.map { (1 - $0) / (1 - Self.successTarget) }
    }
}
