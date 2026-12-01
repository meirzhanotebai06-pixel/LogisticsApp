import Foundation

var checks = 0
func check(_ title: String, _ condition: @autoclosure () -> Bool) {
    precondition(condition(), title)
    checks += 1
    print("PASS \(title)")
}

var window = ServiceLevelWindow()
check("empty window has no SLI", window.successRate == nil && window.latencyP95 == nil && window.errorBudgetUsed == nil)
for i in 1...100 { window.record(ServiceSample(operation: "t", succeeded: i != 1, seconds: Double(i) / 10)) }
check("success rate", window.successRate == 0.99)
check("nearest-rank p95", window.latencyP95 == 9.5)
check("budget overspent at 99% against 99.5% target", abs(window.errorBudgetUsed! - 2) < 1e-9)
for _ in 1...150 { window.record(ServiceSample(operation: "t", succeeded: true, seconds: 1)) }
check("window is bounded", window.samples.count == ServiceLevelWindow.capacity)
print("\(checks) service level checks passed")
