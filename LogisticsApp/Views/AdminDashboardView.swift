import SwiftUI

private enum AdminDockPage: Int, CaseIterable, Identifiable {
    case orders = 0
    case drivers = 1

    var id: Int { rawValue }
}

private enum AdminDriverFilter: String, CaseIterable, Identifiable {
    case all = "Все"
    case pending = "Ожидают"
    case approved = "Подтверждены"
    case rejected = "Отклонены"

    var id: String { rawValue }
}

private enum AdminOrderFilter: Int, CaseIterable, Identifiable {
    case all = 0
    case active = 1
    case history = 2

    var id: Int { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .all: "Все"
        case .active: "Активные"
        case .history: "История"
        }
    }
}

struct AdminDashboardView: View {
    @EnvironmentObject private var authService: AuthService
    @Environment(\.colorScheme) private var colorScheme
    @StateObject private var adminService = AdminService()

    @State private var selectedPage: AdminDockPage = .orders
    @State private var orderFilter: AdminOrderFilter = .all
    @State private var orderSearch = ""
    @State private var driverFilter: AdminDriverFilter = .all
    @State private var driverSearch = ""

    @State private var showSettings = false
    @State private var showProfile = false
    @State private var showMap = false
    @State private var showLogoutAlert = false

    private var pendingDocumentsCount: Int {
        adminService.drivers.reduce(0) { result, driver in
            result + (driver.vehicleInfo?.documents?.allDocuments.filter {
                $0.effectiveVerificationStatus == .pending
            }.count ?? 0)
        }
    }

    private var totalOrdersCount: Int {
        adminService.allFreightRequests.count + adminService.allOrders.count
    }

    private var filteredFreightRequests: [FreightRequest] {
        let q = orderSearch.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return adminService.allFreightRequests.filter { req in
            let matchesFilter: Bool
            switch orderFilter {
            case .all: matchesFilter = true
            case .active: matchesFilter = req.status.isActive
            case .history: matchesFilter = !req.status.isActive
            }
            guard matchesFilter else { return false }
            guard !q.isEmpty else { return true }
            let clientName = adminService.profileNamesByID[req.client_id.lowercased()]?.lowercased() ?? ""
            let carrierName = req.carrier_id.flatMap { adminService.profileNamesByID[$0.lowercased()]?.lowercased() } ?? ""
            return req.displayTrackNumber.lowercased().contains(q)
                || req.title.lowercased().contains(q)
                || req.from_city.lowercased().contains(q)
                || req.to_city.lowercased().contains(q)
                || req.route.lowercased().contains(q)
                || clientName.contains(q)
                || carrierName.contains(q)
        }
    }

    private var filteredLegacyOrders: [Order] {
        let q = orderSearch.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return adminService.allOrders.filter { order in
            let matchesFilter: Bool
            switch orderFilter {
            case .all: matchesFilter = true
            case .active: matchesFilter = order.orderStatus.isActive
            case .history: matchesFilter = !order.orderStatus.isActive
            }
            guard matchesFilter else { return false }
            guard !q.isEmpty else { return true }
            return order.trackNumber.lowercased().contains(q)
                || order.route.lowercased().contains(q)
                || order.clientName.lowercased().contains(q)
                || (order.driverName?.lowercased().contains(q) ?? false)
        }
    }

    private var filteredDrivers: [AppUser] {
        adminService.drivers.filter { driver in
            let docs = driver.vehicleInfo?.documents?.allDocuments ?? []
            let truckVerified = adminService.freightVehiclesByDriver[driver.id.lowercased()]?.verified == true
            let matchesFilter: Bool
            switch driverFilter {
            case .all:
                matchesFilter = true
            case .pending:
                matchesFilter = docs.contains { $0.effectiveVerificationStatus == .pending } || (docs.count == 4 && !truckVerified)
            case .approved:
                matchesFilter = docs.count == 4 && docs.allSatisfy { $0.effectiveVerificationStatus == .approved && !$0.isExpired } && truckVerified
            case .rejected:
                matchesFilter = docs.contains { $0.effectiveVerificationStatus == .rejected }
            }

            let q = driverSearch.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let matchesSearch = q.isEmpty ||
                driver.name.lowercased().contains(q) ||
                driver.email.lowercased().contains(q) ||
                (driver.vehicleInfo?.plateNumber.lowercased().contains(q) ?? false)

            return matchesFilter && matchesSearch
        }
    }

    var body: some View {
        ZStack {
            switch selectedPage {
            case .orders:
                ordersPage
            case .drivers:
                driversPage
            }
        }
        .safeAreaInset(edge: .bottom) {
            bottomDock
        }
        .sheet(isPresented: $showSettings) {
            SettingsView()
                .environmentObject(authService)
        }
        .sheet(isPresented: $showProfile) {
            ProfileView()
                .environmentObject(authService)
        }
        .sheet(isPresented: $showMap) {
            MapView()
                .environmentObject(authService)
        }
        .alert("Жүйеден шығу", isPresented: $showLogoutAlert) {
            Button("Бас тарту", role: .cancel) { }
            Button("Шығу", role: .destructive) {
                authService.logout()
            }
        } message: {
            Text("Сіз шынымен жүйеден шығғыңыз келе ме?")
        }
        .alert("Ошибка", isPresented: Binding(
            get: { adminService.errorMessage != nil },
            set: { if !$0 { adminService.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {
                adminService.errorMessage = nil
            }
        } message: {
            Text(adminService.errorMessage ?? "Неизвестная ошибка")
        }
        .onAppear {
            adminService.startListening()
        }
        .onDisappear {
            adminService.stopListening()
        }
    }

    // MARK: - Bottom Dock Separating Orders & Drivers Pages

    private var bottomDock: some View {
        HStack(spacing: 8) {
            dockItem(
                page: .orders,
                title: "Заказы",
                icon: "shippingbox.fill",
                badge: totalOrdersCount > 0 ? "\(totalOrdersCount)" : nil,
                urgentBadge: false
            )

            dockItem(
                page: .drivers,
                title: "Водители",
                icon: "person.badge.shield.checkmark.fill",
                badge: pendingDocumentsCount > 0 ? "\(pendingDocumentsCount)" : nil,
                urgentBadge: true
            )
        }
        .padding(6)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(LogisticsTint.cardBorder(in: colorScheme), lineWidth: 1)
        }
        .shadow(color: .black.opacity(colorScheme == .dark ? 0.35 : 0.10), radius: 16, x: 0, y: 6)
        .padding(.horizontal, 24)
        .padding(.top, 4)
        .padding(.bottom, 8)
    }

    private func dockItem(
        page: AdminDockPage,
        title: LocalizedStringKey,
        icon: String,
        badge: String?,
        urgentBadge: Bool
    ) -> some View {
        let active = selectedPage == page
        return Button {
            withAnimation(.snappy(duration: 0.22)) {
                selectedPage = page
            }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))

                Text(title)
                    .font(.subheadline.weight(.bold))
                    .lineLimit(1)

                if let badge {
                    Text(verbatim: badge)
                        .font(.caption2.weight(.bold).monospacedDigit())
                        .foregroundStyle(active ? LogisticsTint.primary : .white)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(
                            active
                                ? Color.white
                                : (urgentBadge ? Color.orange : LogisticsTint.primary),
                            in: Capsule()
                        )
                }
            }
            .foregroundStyle(active ? .white : .primary)
            .frame(maxWidth: .infinity, minHeight: 48)
            .padding(.horizontal, 10)
            .background {
                if active {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(LogisticsTint.primary)
                        .shadow(color: LogisticsTint.primary.opacity(0.30), radius: 8, x: 0, y: 4)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(active ? .isSelected : [])
    }

    // MARK: - Top Admin Menu Toolbar

    private var adminMenuButton: some View {
        Menu {
            Button {
                Task { await adminService.reloadAll() }
            } label: {
                Label("Обновить заявки", systemImage: "arrow.clockwise")
            }
            Button {
                showMap = true
            } label: {
                Label("Карта", systemImage: "map")
            }
            Button {
                showProfile = true
            } label: {
                Label("Жеке кабинет", systemImage: "person")
            }
            Button {
                showSettings = true
            } label: {
                Label("Баптаулар", systemImage: "gearshape")
            }
            Button(role: .destructive) {
                showLogoutAlert = true
            } label: {
                Label("Жүйеден шығу", systemImage: "rectangle.portrait.and.arrow.right")
            }
        } label: {
            Image(systemName: "ellipsis.circle")
                .font(.title3)
                .foregroundStyle(LogisticsTint.control(in: colorScheme))
        }
    }

    // MARK: - Page 1: All Orders Page

    private var ordersPage: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    // Metrics Summary
                    HStack(spacing: 12) {
                        AdminMetricTile(
                            title: "Всего",
                            value: totalOrdersCount,
                            tint: LogisticsTint.control(in: colorScheme)
                        )
                        AdminMetricTile(
                            title: "Активные",
                            value: adminService.allFreightRequests.filter(\.status.isActive).count + adminService.allOrders.filter(\.orderStatus.isActive).count,
                            tint: .orange
                        )
                        AdminMetricTile(
                            title: "История",
                            value: adminService.allFreightRequests.filter { !$0.status.isActive }.count + adminService.allOrders.filter { !$0.orderStatus.isActive }.count,
                            tint: .secondary
                        )
                    }

                    // Search by track number / route / client
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(.secondary)
                        TextField("Поиск по трек-номеру (KZ...), маршруту или клиенту", text: $orderSearch)
                            .font(.subheadline)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        if !orderSearch.isEmpty {
                            Button { orderSearch = "" } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 14)
                    .frame(minHeight: 46)
                    .background(LogisticsTint.card(in: colorScheme), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(LogisticsTint.cardBorder(in: colorScheme), lineWidth: 1)
                    }

                    // Status Filter
                    Picker("Заказы", selection: $orderFilter) {
                        ForEach(AdminOrderFilter.allCases) { item in
                            Text(item.title).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)

                    if adminService.isLoading && totalOrdersCount == 0 {
                        ProgressView("Загрузка заявок…")
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 40)
                    } else if filteredFreightRequests.isEmpty && filteredLegacyOrders.isEmpty {
                        ContentUnavailableView(
                            orderSearch.isEmpty ? "Заказов пока нет" : "Сәйкес өтінім жоқ",
                            systemImage: "shippingbox"
                        )
                        .padding(.vertical, 30)
                    } else {
                        LazyVStack(spacing: 12) {
                            ForEach(filteredFreightRequests) { req in
                                NavigationLink {
                                    FreightDetailView(request: req)
                                } label: {
                                    AdminFreightOrderCard(
                                        request: req,
                                        clientName: adminService.profileNamesByID[req.client_id.lowercased()],
                                        carrierName: req.carrier_id.flatMap { adminService.profileNamesByID[$0.lowercased()] }
                                    )
                                }
                                .buttonStyle(.plain)
                            }

                            ForEach(filteredLegacyOrders) { order in
                                AdminLegacyOrderCard(order: order, adminService: adminService)
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 20)
            }
            .scrollIndicators(.hidden)
            .background(LogisticsTint.canvas(in: colorScheme).ignoresSafeArea())
            .navigationTitle("Заказы")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    adminMenuButton
                }
            }
            .refreshable {
                await adminService.reloadAll()
            }
        }
    }

    // MARK: - Page 2: Drivers & Document Verification Page

    private var driversPage: some View {
        NavigationStack {
            Group {
                if adminService.isLoading && adminService.drivers.isEmpty {
                    ProgressView("Загрузка водителей...")
                } else if adminService.drivers.isEmpty {
                    ContentUnavailableView(
                        "Водителей пока нет",
                        systemImage: "person.badge.shield.checkmark",
                        description: Text("Зарегистрированные водители появятся здесь.")
                    )
                } else {
                    List {
                        Section {
                            HStack(spacing: 16) {
                                AdminMetricView(
                                    title: "Водители",
                                    value: adminService.drivers.count,
                                    color: LogisticsTint.control(in: colorScheme)
                                )
                                AdminMetricView(
                                    title: "Ожидают",
                                    value: pendingDocumentsCount,
                                    color: .orange
                                )
                            }
                            .padding(.vertical, 6)

                            Picker("Фильтр", selection: $driverFilter) {
                                ForEach(AdminDriverFilter.allCases) { filter in
                                    Text(LocalizedStringKey(filter.rawValue)).tag(filter)
                                }
                            }
                            .pickerStyle(.menu)
                        }

                        if filteredDrivers.isEmpty {
                            ContentUnavailableView(
                                "Сүзгіге сай жүргізуші жоқ",
                                systemImage: "magnifyingglass",
                                description: Text("Сүзгіні немесе іздеу сөзін өзгертіңіз.")
                            )
                        } else {
                            Section("Документы водителей (\(filteredDrivers.count))") {
                                ForEach(filteredDrivers) { driver in
                                    NavigationLink {
                                        AdminDriverDetailView(driverId: driver.id)
                                            .environmentObject(adminService)
                                    } label: {
                                        AdminDriverRow(
                                            driver: driver,
                                            truckVerified: adminService.freightVehiclesByDriver[driver.id.lowercased()]?.verified == true
                                        )
                                    }
                                }
                            }
                        }
                    }
                    .refreshable {
                        await adminService.reloadDrivers()
                    }
                }
            }
            .searchable(text: $driverSearch, prompt: "Имя, email или госномер")
            .navigationTitle("Водители")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    adminMenuButton
                }
            }
        }
    }
}

// MARK: - Admin Order Cards

private struct AdminMetricTile: View {
    let title: LocalizedStringKey
    let value: Int
    let tint: Color
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(spacing: 4) {
            Text("\(value)")
                .font(.title3.weight(.bold).monospacedDigit())
                .foregroundStyle(tint)
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(LogisticsTint.card(in: colorScheme), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(LogisticsTint.cardBorder(in: colorScheme), lineWidth: 1)
        }
    }
}

private struct AdminFreightOrderCard: View {
    let request: FreightRequest
    let clientName: String?
    let carrierName: String?
    @Environment(\.colorScheme) private var colorScheme

    private var statusColor: Color {
        switch request.status {
        case .dispute: .red
        case .cancelled: .secondary
        case .published, .awaitingConfirmation: .orange
        default: LogisticsTint.control(in: colorScheme)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(verbatim: request.displayTrackNumber)
                    .font(.subheadline.weight(.bold).monospaced())
                    .foregroundStyle(LogisticsTint.control(in: colorScheme))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(LogisticsTint.primary.opacity(0.12), in: RoundedRectangle(cornerRadius: 6, style: .continuous))

                Spacer()

                Text(request.status.title)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(statusColor)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(statusColor.opacity(0.14), in: Capsule())
            }

            HStack(spacing: 6) {
                Text(InterfaceText.value(request.from_city))
                    .font(.headline.weight(.bold))
                Image(systemName: "arrow.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(LogisticsTint.control(in: colorScheme))
                Text(InterfaceText.value(request.to_city))
                    .font(.headline.weight(.bold))
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.secondary)
            }

            Text(request.title)
                .font(.subheadline.weight(.semibold))

            HStack(spacing: 6) {
                Text("\(request.weight_kg, specifier: "%.0f") кг")
                Text(verbatim: "•")
                Text(request.body.title)
                Text(verbatim: "•")
                Text(request.loading.title)
            }
            .font(.caption)
            .foregroundStyle(.secondary)

            Divider().opacity(0.5)

            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 3) {
                    if let clientName, !clientName.isEmpty {
                        Text("Клиент: \(clientName)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    if let carrierName, !carrierName.isEmpty {
                        Text("Водитель: \(carrierName)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Text(request.created_at.formattedFullDateTime())
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                if let price = request.agreed_price {
                    Text(FreightMoney.format(price))
                        .font(.subheadline.weight(.bold).monospacedDigit())
                        .foregroundStyle(LogisticsTint.control(in: colorScheme))
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LogisticsTint.card(in: colorScheme), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(LogisticsTint.cardBorder(in: colorScheme), lineWidth: 1)
        }
    }
}

private struct AdminLegacyOrderCard: View {
    let order: Order
    @ObservedObject var adminService: AdminService
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(order.trackNumber)
                    .font(.subheadline.weight(.bold).monospaced())
                Spacer()
                Text(order.orderStatus.title)
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(order.orderStatus.color.opacity(0.15))
                    .foregroundColor(order.orderStatus.color)
                    .cornerRadius(8)
            }

            Text(order.route)
                .font(.headline)

            HStack {
                Text("Клиент: \(order.clientName)")
                Spacer()
                Text(order.price.formattedTenge(currency: order.currency))
                    .fontWeight(.semibold)
                    .foregroundColor(LogisticsTint.control(in: colorScheme))
            }
            .font(.caption)
            .foregroundColor(.secondary)

            if let driverName = order.driverName {
                Text("Водитель: \(driverName)")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Text(order.createdAt.formattedFullDateTime())
                .font(.caption2)
                .foregroundStyle(.secondary)

            if order.orderStatus.isActive {
                HStack(spacing: 12) {
                    if order.driverId != nil {
                        Button("Снять водителя") {
                            Task { await adminService.unassignDriver(orderId: order.id) }
                        }
                        .buttonStyle(.bordered)
                        .tint(.orange)
                    }

                    Button("Отменить заказ", role: .destructive) {
                        Task { await adminService.cancelOrder(orderId: order.id) }
                    }
                    .buttonStyle(.bordered)
                }
                .font(.caption)
                .disabled(adminService.updatingOrderId == order.id)
            }
        }
        .padding(16)
        .background(LogisticsTint.card(in: colorScheme), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(LogisticsTint.cardBorder(in: colorScheme), lineWidth: 1)
        }
    }
}

private struct AdminMetricView: View {
    let title: String
    let value: Int
    let color: Color

    var body: some View {
        VStack(spacing: 4) {
            Text("\(value)")
                .font(.title2.bold())
                .foregroundColor(color)
            Text(LocalizedStringKey(title))
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

private struct AdminDriverRow: View {
    let driver: AppUser
    let truckVerified: Bool
    @Environment(\.colorScheme) private var colorScheme

    private var pendingCount: Int {
        driver.vehicleInfo?.documents?.allDocuments.filter {
            $0.effectiveVerificationStatus == .pending
        }.count ?? 0
    }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: truckVerified ? "checkmark.shield.fill" : "person.crop.circle")
                .font(.title2)
                .foregroundColor(truckVerified ? LogisticsTint.control(in: colorScheme) : .orange)

            VStack(alignment: .leading, spacing: 4) {
                Text(driver.name)
                    .font(.headline)
                Text(driver.email)
                    .font(.caption)
                    .foregroundColor(.secondary)

                if let vehicle = driver.vehicleInfo {
                    Text("\(vehicle.model) · \(vehicle.plateNumber)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Text(truckVerified ? "Машина подтверждена" : "Машина не подтверждена")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(truckVerified ? LogisticsTint.control(in: colorScheme) : .orange)
            }

            Spacer()

            if pendingCount > 0 {
                Label("\(pendingCount)", systemImage: "clock")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.orange)
                    .accessibilityLabel(Text("Тексерілетін құжаттар: \(pendingCount)"))
            }
        }
        .padding(.vertical, 4)
    }
}

private struct AdminDriverDetailView: View {
    @EnvironmentObject private var adminService: AdminService
    @Environment(\.colorScheme) private var colorScheme
    let driverId: String

    @State private var rejectionRevision: UUID?
    @State private var rejectionType: DocumentType?
    @State private var previewImageURL: URL?

    private var driver: AppUser? {
        adminService.drivers.first { $0.id == driverId }
    }

    private var truckVerified: Bool {
        adminService.freightVehiclesByDriver[driverId.lowercased()]?.verified == true
    }

    var body: some View {
        ScrollView {
            if let driver {
                VStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(driver.name)
                                .font(.title2.bold())
                            Spacer()
                            Text(truckVerified ? "Машина подтверждена" : "Машина не подтверждена")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(truckVerified ? LogisticsTint.control(in: colorScheme) : .orange)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background((truckVerified ? LogisticsTint.primary : Color.orange).opacity(0.14), in: Capsule())
                        }
                        Text(driver.email)
                            .foregroundColor(.secondary)
                        if let phone = driver.phone, !phone.isEmpty {
                            Text(phone)
                                .foregroundColor(.secondary)
                        }
                        if let vehicle = driver.vehicleInfo {
                            Divider()
                            Text("\(vehicle.model) · \(vehicle.plateNumber)")
                                .font(.headline)
                            if !vehicle.capacity.isEmpty {
                                Text("Грузоподъёмность: \(vehicle.capacity)")
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    .background(Color(.secondarySystemGroupedBackground))
                    .cornerRadius(16)

                    if driver.vehicleInfo != nil {
                        NavigationLink {
                            AdminTruckForm(driver: driver)
                                .onDisappear {
                                    Task { await adminService.reloadDrivers() }
                                }
                        } label: {
                            HStack {
                                Image(systemName: "truck.box.fill")
                                Text("Проверить параметры машины")
                                    .fontWeight(.semibold)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.bold))
                            }
                            .foregroundStyle(.white)
                            .padding(16)
                            .frame(maxWidth: .infinity)
                            .background(LogisticsTint.primary, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }

                    ForEach(DocumentType.allCases) { type in
                        let revision = driver.vehicleInfo?.documents?.document(for: type)?.revision
                        AdminDocumentReviewCard(
                            type: type,
                            document: driver.vehicleInfo?.documents?.document(for: type),
                            isUpdating: adminService.updatingDocumentKey == "\(driver.id)-\(type.fieldName)",
                            onPreviewImage: { url in
                                previewImageURL = url
                            },
                            onApprove: {
                                Task {
                                    await adminService.reviewDocument(
                                        driverId: driver.id,
                                        documentType: type,
                                        revision: revision,
                                        status: .approved
                                    )
                                }
                            },
                            onReject: {
                                rejectionRevision = revision
                                rejectionType = type
                            }
                        )
                    }
                }
                .padding()
            } else {
                ProgressView()
                    .padding()
            }
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Проверка документов")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $rejectionType) { type in
            RejectionReasonView(documentTitle: type.title) { reason in
                Task {
                    await adminService.reviewDocument(
                        driverId: driverId,
                        documentType: type,
                        revision: rejectionRevision,
                        status: .rejected,
                        rejectionReason: reason
                    )
                }
            }
        }
        .sheet(isPresented: Binding(
            get: { previewImageURL != nil },
            set: { if !$0 { previewImageURL = nil } }
        )) {
            if let url = previewImageURL {
                AdminImagePreviewSheet(url: url)
            }
        }
    }
}

private struct AdminImagePreviewSheet: View {
    @Environment(\.dismiss) private var dismiss
    let url: URL

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .empty:
                        ProgressView()
                            .tint(.white)
                    case .success(let image):
                        image
                            .resizable()
                            .scaledToFit()
                    case .failure:
                        Text("Не удалось загрузить изображение")
                            .foregroundColor(.white)
                    @unknown default:
                        EmptyView()
                    }
                }
            }
            .navigationTitle("Фото документа")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Закрыть") { dismiss() }
                }
            }
        }
    }
}

private struct AdminDocumentReviewCard: View {
    let type: DocumentType
    let document: DocumentInfo?
    let isUpdating: Bool
    let onPreviewImage: (URL) -> Void
    @State private var viewedRevision: UUID?
    let onApprove: () -> Void
    let onReject: () -> Void

    private var status: DocumentVerificationStatus? {
        document?.effectiveVerificationStatus
    }

    private var statusText: String {
        guard let document else { return InterfaceText.value("Не загружен") }
        if document.isExpired { return InterfaceText.value("Срок истёк") }
        switch status {
        case .approved: return InterfaceText.value("Подтверждён")
        case .rejected: return InterfaceText.value("Отклонён")
        case .pending: return InterfaceText.value("Ожидает проверки")
        case nil: return InterfaceText.value("Не загружен")
        }
    }

    private var statusColor: Color {
        guard let document else { return .secondary }
        if document.isExpired { return .red }
        switch status {
        case .approved: return .green
        case .rejected: return .red
        case .pending: return .orange
        case nil: return .secondary
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(type.title)
                        .font(.headline)
                    Text(statusText)
                        .font(.caption)
                        .foregroundColor(statusColor)
                }
                Spacer()
                Image(systemName: status == .approved ? "checkmark.seal.fill" : "doc.text.magnifyingglass")
                    .font(.title2)
                    .foregroundColor(statusColor)
            }

            if let document {
                Divider()
                AdminDocumentField(title: "Номер", value: document.number)

                if let expiryDate = document.expiryDate {
                    AdminDocumentField(title: "Действителен до", value: expiryDate.formattedDateOnly())
                } else {
                    AdminDocumentField(title: "Срок действия", value: "Бессрочный")
                }

                if let issuedBy = document.issuedBy, !issuedBy.isEmpty {
                    AdminDocumentField(title: "Кем выдан", value: issuedBy)
                }
                if let fullName = document.fullName, !fullName.isEmpty {
                    AdminDocumentField(title: "ФИО", value: fullName)
                }
                if let category = document.category { AdminDocumentField(title: "Категория", value: category) }
                if let company = document.insuranceCompany { AdminDocumentField(title: "Страховая компания", value: company) }
                if let center = document.inspectionCenter { AdminDocumentField(title: "Пункт техосмотра", value: center) }
                if let iin = document.iin, !iin.isEmpty {
                    AdminDocumentField(title: "ИИН", value: iin)
                }
                if let vin = document.vin, !vin.isEmpty {
                    AdminDocumentField(title: "VIN", value: vin)
                }

                if let path = document.fileURL {
                    PrivateDocumentPreview(path: path) { url in
                        viewedRevision = document.revision
                        onPreviewImage(url)
                    }
                }

                if let reason = document.rejectionReason, !reason.isEmpty {
                    Text("Причина: \(reason)")
                        .font(.caption)
                        .foregroundColor(.red)
                }

                HStack(spacing: 12) {
                    Button(action: onReject) {
                        Label("Отклонить", systemImage: "xmark")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .tint(.red)

                    Button(action: onApprove) {
                        if isUpdating {
                            ProgressView()
                                .frame(maxWidth: .infinity)
                        } else {
                            Label("Подтвердить", systemImage: "checkmark")
                                .frame(maxWidth: .infinity)
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(LogisticsTint.primary)
                    .disabled(document.isExpired || document.revision == nil || viewedRevision != document.revision)
                }
                .disabled(isUpdating)
                if viewedRevision != document.revision {
                    Text("Откройте фото перед подтверждением.").font(.caption)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
        .cornerRadius(16)
        .shadow(color: .black.opacity(0.06), radius: 4, y: 2)
    }
}

private struct AdminDocumentField: View {
    let title: String
    let value: String

    var body: some View {
        HStack(alignment: .top) {
            Text(LocalizedStringKey(title))
                .foregroundColor(.secondary)
            Spacer()
            Text(value)
                .multilineTextAlignment(.trailing)
        }
        .font(.subheadline)
    }
}

private struct RejectionReasonView: View {
    @Environment(\.dismiss) private var dismiss
    let documentTitle: String
    let onSubmit: (String) -> Void

    @State private var reason = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Причина отклонения") {
                    TextField("Что необходимо исправить", text: $reason, axis: .vertical)
                        .lineLimit(3...6)
                }
            }
            .navigationTitle(documentTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Отклонить") {
                        onSubmit(reason.trimmingCharacters(in: .whitespacesAndNewlines))
                        dismiss()
                    }
                    .disabled(reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}
