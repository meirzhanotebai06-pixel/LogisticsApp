import SwiftUI

struct ContentView: View {
    @EnvironmentObject var authService: AuthService
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Group {
            if authService.isLoading && !authService.isAuthenticated {
                VStack(spacing: 16) {
                    ProgressView()
                        .scaleEffect(1.3)
                    Text("Жүктелуде...")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(.systemGroupedBackground))
            } else if authService.isAuthenticated, let user = authService.currentUser {
                Group {
                    switch user.userType {
                    case .client:
                        ClientMainView()
                            .tint(LogisticsTint.control(in: colorScheme))
                    case .admin:
                        AdminDashboardView()
                            .tint(LogisticsTint.control(in: colorScheme))
                    case .driver:
                        FreightWorkspaceView()
                            .tint(LogisticsTint.control(in: colorScheme))
                    }
                }
                .id(user.id + user.userType.rawValue)
            } else {
                LoginView()
            }
        }
        .animation(.default, value: authService.isAuthenticated)
    }
}
