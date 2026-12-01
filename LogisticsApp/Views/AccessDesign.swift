import SwiftUI

enum LogisticsTint {
    static let primary = Color(red: 0.04, green: 0.38, blue: 0.39)
    static let primaryBright = Color(red: 0.07, green: 0.48, blue: 0.49)
    static let darkModeControl = Color(red: 0.28, green: 0.76, blue: 0.77)
    static let panel = Color(red: 0.05, green: 0.18, blue: 0.23)

    static func control(in scheme: ColorScheme) -> Color {
        scheme == .dark ? darkModeControl : primary
    }

    static func canvas(in scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(uiColor: .systemGroupedBackground)
            : Color(red: 0.957, green: 0.969, blue: 0.976)
    }

    static func card(in scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(uiColor: .secondarySystemGroupedBackground)
            : .white
    }

    static func recessed(in scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(uiColor: .tertiarySystemGroupedBackground)
            : Color(red: 0.965, green: 0.975, blue: 0.980)
    }

    static func cardBorder(in scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color.white.opacity(0.09)
            : Color(red: 0.05, green: 0.18, blue: 0.23).opacity(0.09)
    }

    static var heroGradient: LinearGradient {
        LinearGradient(
            colors: [
                panel,
                Color(red: 0.04, green: 0.27, blue: 0.31),
                primary
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

struct AppearancePicker: View {
    @AppStorage("appTheme") private var theme = AppTheme.system.rawValue

    var body: some View {
        Picker(selection: $theme) {
            ForEach(AppTheme.allCases) { option in
                Label(option.title, systemImage: option.icon).tag(option.rawValue)
            }
        } label: {
            Label("Тақырып", systemImage: "circle.lefthalf.filled")
        }
    }
}

struct LanguagePillMenu: View {
    @AppStorage("interfaceLanguage") private var language = "kk"
    @Environment(\.colorScheme) private var colorScheme

    private var currentTitle: String {
        language == "ru" ? "Русский" : "Қазақша"
    }

    var body: some View {
        Menu {
            Button {
                language = "kk"
            } label: {
                HStack {
                    Text(verbatim: "Қазақша")
                    if language != "ru" { Image(systemName: "checkmark") }
                }
            }
            Button {
                language = "ru"
            } label: {
                HStack {
                    Text(verbatim: "Русский")
                    if language == "ru" { Image(systemName: "checkmark") }
                }
            }
        } label: {
            HStack(spacing: 6) {
                Text(verbatim: currentTitle)
                    .font(.subheadline.weight(.semibold))
                Image(systemName: "chevron.down")
                    .font(.caption.weight(.bold))
            }
            .foregroundStyle(LogisticsTint.control(in: colorScheme))
            .padding(.horizontal, 14)
            .frame(minHeight: 38)
            .background(LogisticsTint.card(in: colorScheme), in: Capsule())
            .overlay {
                Capsule()
                    .strokeBorder(LogisticsTint.cardBorder(in: colorScheme), lineWidth: 1)
            }
            .shadow(color: .black.opacity(colorScheme == .dark ? 0 : 0.04), radius: 6, x: 0, y: 2)
        }
        .frame(minHeight: 44)
        .accessibilityLabel(Text("Қазақша / Русский"))
    }
}

struct ThemeCircleMenuButton: View {
    @AppStorage("appTheme") private var theme = AppTheme.system.rawValue
    @Environment(\.colorScheme) private var colorScheme

    private var activeIcon: String {
        switch AppTheme(rawValue: theme) ?? .system {
        case .system: "circle.lefthalf.filled"
        case .light: "sun.max"
        case .dark: "moon"
        }
    }

    var body: some View {
        Menu {
            AppearancePicker()
        } label: {
            Image(systemName: activeIcon)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(LogisticsTint.control(in: colorScheme))
                .frame(width: 38, height: 38)
                .background(LogisticsTint.card(in: colorScheme), in: Circle())
                .overlay {
                    Circle().strokeBorder(LogisticsTint.cardBorder(in: colorScheme), lineWidth: 1)
                }
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(Text("Тақырып"))
    }
}

struct StitchRoleSelector: View {
    @Binding var selection: UserType
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(spacing: 6) {
            roleTab(
                role: .client,
                title: "Тапсырыс беруші",
                icon: "shippingbox"
            )
            roleTab(
                role: .driver,
                title: "Тасымалдаушы",
                icon: "truck.box"
            )
        }
        .padding(5)
        .background(
            colorScheme == .dark
                ? Color.white.opacity(0.07)
                : LogisticsTint.panel.opacity(0.07),
            in: RoundedRectangle(cornerRadius: 18, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(LogisticsTint.cardBorder(in: colorScheme), lineWidth: 1)
        }
    }

    private func roleTab(role: UserType, title: LocalizedStringKey, icon: String) -> some View {
        let isSelected = selection == role
        return Button {
            withAnimation(.snappy(duration: 0.22)) {
                selection = role
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(LogisticsTint.control(in: colorScheme))
                Text(title)
                    .font(.footnote.weight(isSelected ? .bold : .medium))
                    .foregroundStyle(isSelected ? .primary : .secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .frame(maxWidth: .infinity, minHeight: 40)
            .padding(.horizontal, 8)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(LogisticsTint.card(in: colorScheme))
                        .shadow(color: .black.opacity(colorScheme == .dark ? 0.25 : 0.06), radius: 5, x: 0, y: 2)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

struct AccessLayout<Content: View>: View {
    let title: LocalizedStringKey
    let subtitle: LocalizedStringKey
    @ViewBuilder let content: Content
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("interfaceLanguage") private var language = "kk"

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 12) {
                        brand
                        Spacer(minLength: 8)
                        preferences
                    }
                    VStack(alignment: .leading, spacing: 10) {
                        brand
                        preferences
                    }
                }

                heroBanner

                content
            }
            .frame(maxWidth: 508)
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 28)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .background(LogisticsTint.canvas(in: colorScheme).ignoresSafeArea())
        .environment(\.locale, Locale(identifier: language))
    }

    private var brand: some View {
        Text(verbatim: "LogisticsApp")
            .font(.title3.weight(.bold))
            .tracking(-0.3)
    }

    private var preferences: some View {
        HStack(spacing: 6) {
            LanguagePillMenu()
            ThemeCircleMenuButton()
        }
    }

    private var heroBanner: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Image(systemName: "truck.box.fill")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(width: 48, height: 48)
                    .background(.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(.white.opacity(0.16), lineWidth: 1)
                    }
                    .accessibilityHidden(true)

                Spacer()

                Image(systemName: "arrow.up.right")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Color(red: 0.55, green: 0.88, blue: 0.86))
                    .accessibilityHidden(true)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.system(size: 30, weight: .heavy))
                    .tracking(-0.5)
                    .accessibilityAddTraits(.isHeader)

                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.84))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .foregroundStyle(.white)
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            ZStack {
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .fill(LogisticsTint.heroGradient)

                Circle()
                    .fill(LogisticsTint.primaryBright.opacity(0.32))
                    .frame(width: 140, height: 140)
                    .blur(radius: 32)
                    .offset(x: 120, y: -50)

                Circle()
                    .fill(Color.white.opacity(0.10))
                    .frame(width: 110, height: 110)
                    .blur(radius: 26)
                    .offset(x: 110, y: 60)
            }
            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        }
        .shadow(color: LogisticsTint.panel.opacity(colorScheme == .dark ? 0.35 : 0.16), radius: 18, x: 0, y: 10)
    }
}

struct AccessField<Content: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder let content: Content
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)
                .accessibilityHidden(true)

            content
                .padding(.horizontal, 16)
                .frame(minHeight: 52)
                .background(
                    LogisticsTint.card(in: colorScheme),
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(LogisticsTint.cardBorder(in: colorScheme), lineWidth: 1)
                        .allowsHitTesting(false)
                }
                .shadow(color: .black.opacity(colorScheme == .dark ? 0 : 0.025), radius: 6, x: 0, y: 2)
        }
    }
}

struct AccessPasswordField: View {
    let title: LocalizedStringKey
    let prompt: LocalizedStringKey
    let contentType: UITextContentType
    @Binding var password: String
    @State private var visible = false
    @FocusState private var focused: Bool
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        AccessField(title: title) {
            HStack(spacing: 4) {
                Group {
                    if visible { TextField(prompt, text: $password) }
                    else { SecureField(prompt, text: $password) }
                }
                .textContentType(contentType)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .focused($focused)
                .accessibilityLabel(Text(title))

                Button {
                    let wasFocused = focused
                    visible.toggle()
                    if wasFocused { Task { @MainActor in focused = true } }
                } label: {
                    Image(systemName: visible ? "eye.slash" : "eye")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(visible ? LogisticsTint.control(in: colorScheme) : .secondary)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(visible ? Text("Құпия сөзді жасыру") : Text("Құпия сөзді көрсету"))
            }
        }
    }
}

struct AccessSubmit: View {
    let title: LocalizedStringKey
    let busy: Bool
    var icon: String? = nil
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.colorScheme) private var colorScheme

    private var placesIconTrailing: Bool {
        guard let icon else { return false }
        return icon == "arrow.right" || icon == "chevron.right"
    }

    var body: some View {
        Button(action: action) {
            Group {
                if busy {
                    ProgressView()
                        .tint(.white)
                        .accessibilityLabel(Text(title))
                } else if let icon {
                    if placesIconTrailing {
                        HStack(spacing: 8) {
                            Text(title).fontWeight(.semibold)
                            Image(systemName: icon)
                                .font(.subheadline.weight(.bold))
                        }
                    } else {
                        HStack(spacing: 8) {
                            Image(systemName: icon)
                                .font(.subheadline.weight(.bold))
                            Text(title).fontWeight(.semibold)
                        }
                    }
                } else {
                    Text(title).fontWeight(.semibold)
                }
            }
            .font(.body)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 52)
            .padding(.horizontal, 18)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(isEnabled ? LogisticsTint.primary : LogisticsTint.primary.opacity(0.42))
            )
            .shadow(
                color: isEnabled ? LogisticsTint.primary.opacity(colorScheme == .dark ? 0.35 : 0.28) : .clear,
                radius: 12,
                x: 0,
                y: 6
            )
        }
        .buttonStyle(.plain)
    }
}
