import SwiftUI

struct RegistrationView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var authService: AuthService

    @State private var email = ""
    @State private var password = ""
    @State private var confirmPassword = ""
    @State private var name = ""
    @State private var phone = ""
    @State private var selectedUserType: UserType
    @State private var isLoading = false
    @State private var errorMessage = ""

    init(initialRole: UserType = .client) {
        _selectedUserType = State(initialValue: initialRole == .driver ? .driver : .client)
    }

    var body: some View {
        NavigationStack {
            AccessLayout(title: "Аккаунт ашу", subtitle: "Жұмыс түрін таңдап, байланыс деректеріңізді енгізіңіз.") {
                VStack(alignment: .leading, spacing: 16) {
                    StitchRoleSelector(selection: $selectedUserType)
                        .accessibilityLabel(Text("Аккаунт түрі"))

                    Text(selectedUserType == .client ? "Тасымалдауға өтінім жасап, ұсыныстарды салыстырасыз." : "Өтінімдерді қарап, рейс бағасын ұсынасыз.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    AccessField(title: "Аты-жөні") {
                        TextField("Аты-жөні", text: $name, prompt: Text("Айдар Нұрлан"))
                            .textInputAutocapitalization(.words).textContentType(.name)
                    }

                    AccessField(title: "Телефон нөмірі") {
                        TextField("Телефон нөмірі", text: $phone, prompt: Text("+77001234567"))
                            .keyboardType(.phonePad).textContentType(.telephoneNumber)
                    }
                    if !phone.isEmpty && !AuthValidation.isValidPhone(phone) {
                        Text("Мысалы: +77001234567 немесе 87001234567")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }

                    AccessField(title: "Электрондық пошта") {
                        TextField("Электрондық пошта", text: $email, prompt: Text(verbatim: "example@domain.com"))
                            .keyboardType(.emailAddress).textInputAutocapitalization(.never)
                            .autocorrectionDisabled().textContentType(.emailAddress)
                    }

                    AccessPasswordField(title: "Құпия сөз", prompt: "Кемінде 6 таңба", contentType: .newPassword, password: $password)

                    AccessPasswordField(title: "Құпия сөзді растау", prompt: "Құпия сөзді қайта енгізіңіз", contentType: .newPassword, password: $confirmPassword)

                    if !confirmPassword.isEmpty && password != confirmPassword {
                        Label("Құпия сөздер сәйкес келмейді", systemImage: "exclamationmark.circle.fill")
                            .font(.subheadline)
                            .foregroundStyle(.red)
                    }
                    if !errorMessage.isEmpty {
                        Label(errorMessage, systemImage: "exclamationmark.circle.fill")
                            .font(.subheadline)
                            .foregroundStyle(.red)
                    }

                    AccessSubmit(title: "Тіркелу", busy: isLoading, icon: "arrow.right", action: register)
                        .disabled(!isFormValid || isLoading)
                        .padding(.top, 4)
                }
            }
            .navigationTitle("Тіркелу")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Бас тарту") {
                        dismiss()
                    }
                }
            }
        }
    }

    private var isFormValid: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        AuthValidation.isValidPhone(phone) &&
        !email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        AuthValidation.isValidPassword(password) &&
        password == confirmPassword
    }

    private func register() {
        errorMessage = ""
        isLoading = true

        authService.register(
            email: email,
            password: password,
            name: name,
            phone: phone,
            userType: selectedUserType
        ) { success, message in
            isLoading = false
            if success {
                dismiss()
            } else {
                errorMessage = message ?? InterfaceText.value("Тіркелу кезінде қате орын алды")
            }
        }
    }
}
