import SwiftUI

enum AppTheme: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return InterfaceText.value("Жүйелік")
        case .light: return InterfaceText.value("Жарық")
        case .dark: return InterfaceText.value("Қараңғы")
        }
    }

    var icon: String {
        switch self {
        case .system: "circle.lefthalf.filled"
        case .light: "sun.max"
        case .dark: "moon"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

struct InterfaceLanguagePicker: View {
    @AppStorage("interfaceLanguage") private var language = "kk"
    var body: some View {
        Picker("Қазақша / Русский", selection: $language) {
            Text(verbatim: "Қазақша").tag("kk")
            Text(verbatim: "Русский").tag("ru")
        }
    }
}

@main
struct LogisticsApp: App {
    @StateObject private var authService = AuthService()
    @AppStorage("appTheme") private var appThemeRaw = AppTheme.system.rawValue

    @AppStorage("interfaceLanguage") private var language = "kk"
    private var selectedTheme: AppTheme {
        AppTheme(rawValue: appThemeRaw) ?? .system
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(authService)
                .environment(\.locale, Locale(identifier: language))
                .preferredColorScheme(selectedTheme.colorScheme)
        }
    }
}
