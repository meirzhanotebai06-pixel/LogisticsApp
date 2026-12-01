import Foundation
import OSLog
import Combine

/// Локальный сбор SLI на устройстве. Хранит только имя операции, результат и длительность —
/// без идентификаторов пользователей и содержимого запросов.
@MainActor
final class ServiceMonitor: ObservableObject {
    static let shared = ServiceMonitor()
    private static let storageKey = "serviceLevelWindow"
    private let logger = Logger(subsystem: "LogisticsApp", category: "SLO")

    @Published private(set) var window: ServiceLevelWindow

    private init() {
        window = UserDefaults.standard.data(forKey: Self.storageKey)
            .flatMap { try? JSONDecoder().decode(ServiceLevelWindow.self, from: $0) } ?? ServiceLevelWindow()
    }

    func record(operation: String, succeeded: Bool, since start: Date) {
        let seconds = Date().timeIntervalSince(start)
        window.record(ServiceSample(operation: operation, succeeded: succeeded, seconds: seconds))
        if let data = try? JSONEncoder().encode(window) { UserDefaults.standard.set(data, forKey: Self.storageKey) }
        if let used = window.errorBudgetUsed, used >= 0.5 {
            logger.warning("Error budget used: \(used, format: .fixed(precision: 2))")
        }
    }
}
