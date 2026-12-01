import SwiftUI

struct LoginView: View {
    @EnvironmentObject var authService: AuthService
    @Environment(\.colorScheme) private var colorScheme
    @State private var showRegistration = false
    @State private var registrationRole = UserType.client
    @State private var showForgotPassword = false

    @State private var email = ""
    @State private var password = ""
    @State private var isLoading = false
    @State private var errorMessage = ""
    @State private var successMessage = ""

    var body: some View {
        NavigationStack {
            AccessLayout(title: "Кіру", subtitle: "Жүк тасымалына өтінім беріңіз немесе рейске баға ұсыныңыз.") {
                VStack(alignment: .leading, spacing: 16) {
                    StitchRoleSelector(selection: $registrationRole)
                        .accessibilityLabel(Text("Роль для нового аккаунта"))

                    VStack(alignment: .leading, spacing: 14) {
                        AccessField(title: "Электрондық пошта") {
                            TextField("Электрондық пошта", text: $email, prompt: Text(verbatim: "example@domain.com"))
                                .keyboardType(.emailAddress)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .textContentType(.username)
                        }

                        AccessPasswordField(title: "Құпия сөз", prompt: "Құпия сөз", contentType: .password, password: $password)

                        Button {
                            showForgotPassword = true
                        } label: {
                            Text("Құпия сөзді ұмыттыңыз ба?")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(LogisticsTint.control(in: colorScheme))
                                .frame(minHeight: 44, alignment: .leading)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }

                    if !successMessage.isEmpty {
                        Label(successMessage, systemImage: "checkmark.circle.fill")
                            .font(.subheadline)
                            .foregroundStyle(LogisticsTint.control(in: colorScheme))
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(LogisticsTint.primary.opacity(0.10), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }

                    if !errorMessage.isEmpty {
                        Label(errorMessage, systemImage: "exclamationmark.circle.fill")
                            .font(.subheadline)
                            .foregroundStyle(.red)
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.red.opacity(0.10), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }

                    VStack(spacing: 12) {
                        AccessSubmit(title: "Кіру", busy: isLoading, icon: "arrow.right", action: login)
                            .disabled(!isLoginFormValid || isLoading)

                        Button {
                            showRegistration = true
                        } label: {
                            Text("Аккаунт ашу")
                                .font(.body.weight(.semibold))
                                .foregroundStyle(LogisticsTint.control(in: colorScheme))
                                .frame(maxWidth: .infinity, minHeight: 52)
                                .background(
                                    LogisticsTint.primary.opacity(colorScheme == .dark ? 0.18 : 0.10),
                                    in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                                )
                                .overlay {
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .strokeBorder(LogisticsTint.primary.opacity(0.24), lineWidth: 1)
                                }
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.top, 4)

                    HStack(spacing: 6) {
                        Image(systemName: "checkmark.shield.fill")
                            .font(.caption)
                            .foregroundStyle(LogisticsTint.control(in: colorScheme))
                            .accessibilityHidden(true)
                        Text("Қауіпсіз және шифрланған жүйе")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 12)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showRegistration) {
                RegistrationView(initialRole: registrationRole)
                    .environmentObject(authService)
            }
            .sheet(isPresented: $showForgotPassword) {
                ForgotPasswordView(initialEmail: email) { resetEmail in
                    successMessage = String(format: InterfaceText.value("Қалпына келтіру сілтемесі %@ мекенжайына жіберілді."), resetEmail)
                    errorMessage = ""
                }
                .environmentObject(authService)
            }
        }
    }

    private var isLoginFormValid: Bool {
        !email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !password.isEmpty
    }

    private func login() {
        errorMessage = ""
        successMessage = ""
        isLoading = true

        authService.login(email: email, password: password) { success, message in
            isLoading = false
            if !success {
                errorMessage = message ?? InterfaceText.value("Кіру кезінде қате орын алды")
            }
        }
    }
}

private struct ForgotPasswordView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var authService: AuthService
    @AppStorage("interfaceLanguage") private var language = "kk"
    @State var email: String
    let onSuccess: (String) -> Void

    @State private var isSending = false
    @State private var errorMessage = ""

    init(initialEmail: String, onSuccess: @escaping (String) -> Void) {
        _email = State(initialValue: initialEmail)
        self.onSuccess = onSuccess
    }

    var body: some View {
        NavigationStack {
            Form {
                Section(
                    header: Text("Құпия сөзді қалпына келтіру"),
                    footer: Text("Тіркелген email мекенжайыңызға қалпына келтіру сілтемесі жіберіледі.")
                ) {
                    TextField("Электрондық пошта", text: $email, prompt: Text(verbatim: "example@domain.com"))
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }

                if !errorMessage.isEmpty {
                    Section {
                        Text(errorMessage)
                            .foregroundColor(.red)
                            .font(.caption)
                    }
                }

                Section {
                    Button {
                        Task { await sendReset() }
                    } label: {
                        if isSending {
                            ProgressView()
                                .frame(maxWidth: .infinity)
                        } else {
                            Text("Сілтеме жіберу")
                                .fontWeight(.semibold)
                                .frame(maxWidth: .infinity)
                        }
                    }
                    .disabled(email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isSending)
                }
            }
            .navigationTitle("Құпия сөзді қалпына келтіру")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Жабу") { dismiss() }
                }
            }
        }
        .environment(\.locale, Locale(identifier: language))
    }

    private func sendReset() async {
        errorMessage = ""
        isSending = true
        defer { isSending = false }

        do {
            let trimmed = email.trimmingCharacters(in: .whitespacesAndNewlines)
            try await authService.resetPassword(email: trimmed)
            onSuccess(trimmed)
            dismiss()
        } catch {
            errorMessage = InterfaceText.value("Сілтеме жіберілмеді. Пошта мекенжайын тексеріңіз.")
        }
    }
}
