import SwiftUI

/// ЛЗ 8/11: SLI этого устройства против SLO.
struct ServiceDiagnosticsSection: View {
    @ObservedObject private var monitor = ServiceMonitor.shared

    var body: some View {
        Section("Надёжность сервиса") {
            let window = monitor.window
            if let success = window.successRate, let p95 = window.latencyP95, let used = window.errorBudgetUsed {
                row("Операций", "\(window.samples.count)")
                row("Успешные операции", success.formatted(.percent.precision(.fractionLength(1))))
                row("Время ответа p95", "\(p95.formatted(.number.precision(.fractionLength(2)))) / \(ServiceLevelWindow.latencyTargetSeconds.formatted()) с")
                row("Израсходовано бюджета ошибок", used.formatted(.percent.precision(.fractionLength(0))))
            } else {
                Text("Пока нет данных").foregroundStyle(.secondary)
            }
        }
    }

    private func row(_ title: LocalizedStringKey, _ value: String) -> some View {
        LabeledContent { Text(verbatim: value) } label: { Text(title) }
    }
}
