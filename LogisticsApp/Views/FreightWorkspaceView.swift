import SwiftUI

struct FreightWorkspaceView: View {
    @EnvironmentObject private var auth: AuthService
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var colorScheme
    @StateObject private var service = FreightService()
    @State private var vehicle = false
    @State private var tariffs = false
    @State private var history = false
    @State private var profile = false
    @State private var settings = false
    @State private var showMap = false
    @State private var verifiedTruck: FreightVehicle?
    @State private var searchedRequest: FreightRequest?
    @State private var showNotFoundAlert = false
    @State private var search = ""
    @State private var filter = 0

    private var isDriverVerifiedForOrders: Bool {
        verifiedTruck?.verified == true
    }

    private var rows: [FreightRequest] {
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        return service.requests.filter { row in
            let statusMatches = filter == 0 || (filter == 1 ? row.status.isActive : !row.status.isActive)
            let searchable = [row.displayTrackNumber, row.title, row.route, row.from_city, row.to_city]
            return statusMatches && (query.isEmpty || searchable.contains { $0.localizedCaseInsensitiveContains(query) })
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    topNavigationRow

                    Text("Грузовые рейсы")
                        .font(.system(size: 30, weight: .heavy))
                        .tracking(-0.5)
                        .accessibilityAddTraits(.isHeader)

                    trackSearchBar

                    workspaceIntro

                    segmentedFilterBar

                    contentList
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .background(LogisticsTint.canvas(in: colorScheme).ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .refreshable { await reloadWorkspace() }
            .navigationDestination(item: $searchedRequest) { request in
                FreightDetailView(request: request)
            }
            .sheet(isPresented: $vehicle, onDismiss: {
                Task { await refreshVerifiedTruck() }
            }) {
                VehicleInfoView()
            }
            .sheet(isPresented: $tariffs) { TariffsView() }
            .sheet(isPresented: $settings) { SettingsView() }
            .sheet(isPresented: $profile) { ProfileView() }
            .sheet(isPresented: $history) { DriverView() }
            .sheet(isPresented: $showMap) { MapView() }
            .alert("Тапсырыс табылмады", isPresented: $showNotFoundAlert) {
                Button("OK", role: .cancel) { }
            } message: {
                Text("Бұл трек-номермен тапсырыс табылмады")
            }
            .alert("Не удалось обновить данные", isPresented: Binding(get: { service.error != nil && !service.requests.isEmpty }, set: { if !$0 { service.error = nil } })) {
                Button("Понятно") { service.error = nil }
            } message: { Text(service.error ?? "") }
            .onAppear { service.startRealtime() }
            .onDisappear { service.stopRealtime() }
            .task { await reloadWorkspace() }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { Task { await reloadWorkspace() } }
            }
        }
    }

    private func reloadWorkspace() async {
        await service.load()
        await refreshVerifiedTruck()
    }

    private func refreshVerifiedTruck() async {
        guard let user = auth.currentUser, user.userType == .driver else {
            verifiedTruck = nil
            return
        }
        verifiedTruck = try? await service.vehicle(user.id)
    }

    // MARK: - Top Navigation Row

    private var topNavigationRow: some View {
        HStack(spacing: 10) {
            Button {
                Task { await reloadWorkspace() }
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(LogisticsTint.control(in: colorScheme))
                    .frame(width: 40, height: 40)
                    .background(LogisticsTint.card(in: colorScheme), in: Circle())
                    .overlay {
                        Circle().strokeBorder(LogisticsTint.cardBorder(in: colorScheme), lineWidth: 1)
                    }
                    .shadow(color: .black.opacity(colorScheme == .dark ? 0 : 0.04), radius: 6, x: 0, y: 2)
                    .frame(minWidth: 44, minHeight: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Обновить заявки")
            .disabled(service.busy)

            Spacer()

            Button {
                showMap = true
            } label: {
                Image(systemName: "map")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(LogisticsTint.control(in: colorScheme))
                    .frame(width: 40, height: 40)
                    .background(LogisticsTint.card(in: colorScheme), in: Circle())
                    .overlay {
                        Circle().strokeBorder(LogisticsTint.cardBorder(in: colorScheme), lineWidth: 1)
                    }
                    .shadow(color: .black.opacity(colorScheme == .dark ? 0 : 0.04), radius: 6, x: 0, y: 2)
                    .frame(minWidth: 44, minHeight: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Карта")

            Menu {
                Button("Карта", systemImage: "map") { showMap = true }
                Button("Баптаулар", systemImage: "gearshape") { settings = true }
                Button("Классы и цены", systemImage: "tag") { tariffs = true }
                if auth.currentUser?.userType == .driver {
                    Button("Старые заказы", systemImage: "archivebox") { history = true }
                }
                Button("Профиль", systemImage: "person") { profile = true }
                Button("Выйти", systemImage: "rectangle.portrait.and.arrow.right", role: .destructive) { auth.logout() }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(LogisticsTint.control(in: colorScheme))
                    .frame(width: 40, height: 40)
                    .background(LogisticsTint.card(in: colorScheme), in: Circle())
                    .overlay {
                        Circle().strokeBorder(LogisticsTint.cardBorder(in: colorScheme), lineWidth: 1)
                    }
                    .shadow(color: .black.opacity(colorScheme == .dark ? 0 : 0.04), radius: 6, x: 0, y: 2)
                    .frame(minWidth: 44, minHeight: 44)
            }
            .accessibilityLabel("Жұмыс мәзірі")
        }
    }

    // MARK: - Unified Track Number Search Bar

    private var trackSearchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)

            TextField("Поиск по трек-номеру (KZ...) или маршруту", text: $search)
                .font(.subheadline.weight(.medium))
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .onSubmit {
                    Task { await searchByTrackIfNeeded() }
                }

            if !search.isEmpty {
                Button {
                    search = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                        .frame(minWidth: 36, minHeight: 36)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 48)
        .background(
            colorScheme == .dark
                ? Color.white.opacity(0.08)
                : LogisticsTint.primary.opacity(0.08),
            in: RoundedRectangle(cornerRadius: 16, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(LogisticsTint.cardBorder(in: colorScheme), lineWidth: 1)
        }
    }

    private func searchByTrackIfNeeded() async {
        let trimmed = search.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, rows.isEmpty else { return }
        if let found = await service.findRequestByTrackNumber(trimmed) {
            searchedRequest = found
        } else if trimmed.uppercased().hasPrefix("KZ") {
            showNotFoundAlert = true
        }
    }

    // MARK: - Segmented Filter Tabs

    private var segmentedFilterBar: some View {
        HStack(spacing: 4) {
            filterTab(title: "Все", tag: 0)
            filterTab(title: "Активные", tag: 1)
            filterTab(title: "История", tag: 2)
        }
        .padding(4)
        .background(
            colorScheme == .dark
                ? Color.white.opacity(0.07)
                : LogisticsTint.panel.opacity(0.07),
            in: RoundedRectangle(cornerRadius: 16, style: .continuous)
        )
    }

    private func filterTab(title: LocalizedStringKey, tag: Int) -> some View {
        let selected = filter == tag
        return Button {
            withAnimation(.snappy(duration: 0.2)) {
                filter = tag
            }
        } label: {
            Text(title)
                .font(.caption.weight(selected ? .bold : .semibold))
                .foregroundStyle(selected ? LogisticsTint.control(in: colorScheme) : .secondary)
                .frame(maxWidth: .infinity, minHeight: 36)
                .background {
                    if selected {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(LogisticsTint.card(in: colorScheme))
                            .shadow(color: .black.opacity(colorScheme == .dark ? 0.2 : 0.05), radius: 4, x: 0, y: 2)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    // MARK: - Content List

    @ViewBuilder
    private var contentList: some View {
        if service.busy && service.requests.isEmpty {
            ProgressView("Загрузка заявок…")
                .frame(maxWidth: .infinity)
                .padding(.vertical, 40)
        } else if let error = service.error, service.requests.isEmpty {
            ContentUnavailableView {
                Label("Не удалось обновить данные", systemImage: "exclamationmark.circle")
            } description: {
                Text(error)
            } actions: {
                Button("Повторить загрузку") { Task { await reloadWorkspace() } }
                    .buttonStyle(.bordered)
                    .tint(LogisticsTint.control(in: colorScheme))
            }
            .padding(.vertical, 24)
        } else if rows.isEmpty {
            ContentUnavailableView(
                search.isEmpty ? "Заявок пока нет" : "Сәйкес өтінім жоқ",
                systemImage: search.isEmpty ? "truck.box" : "magnifyingglass",
                description: Text(emptyMessage)
            )
            .padding(.vertical, 24)
        } else {
            LazyVStack(spacing: 14) {
                ForEach(rows) { request in
                    NavigationLink {
                        FreightDetailView(request: request)
                    } label: {
                        WorkspaceRequestCard(
                            request: request,
                            driver: auth.currentUser?.userType == .driver,
                            canTakeOrders: isDriverVerifiedForOrders
                        )
                    }
                    .buttonStyle(.plain)
                }

                if service.hasMore {
                    Button("Загрузить следующие заявки") {
                        Task { await service.load(reset: false) }
                    }
                    .font(.subheadline.weight(.semibold))
                    .tint(LogisticsTint.control(in: colorScheme))
                    .disabled(service.busy)
                    .padding(.top, 6)
                }
            }
        }
    }

    private var emptyMessage: LocalizedStringKey {
        if !search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return "Іздеу сөзін өзгертіп көріңіз." }
        if filter == 1 { return "Белсенді рейстер осы жерде көрсетіледі." }
        if filter == 2 { return "Аяқталған және тоқтатылған рейстер осы жерде көрсетіледі." }
        switch auth.currentUser?.userType {
        case .driver: return "Жаңа өтінімдерді көру үшін тізімді жаңартыңыз."
        default: return "Жарияланған өтінімдер осы жерде көрсетіледі."
        }
    }

    // MARK: - Driver Hero Banner

    @ViewBuilder
    private var workspaceIntro: some View {
        if auth.currentUser?.userType == .driver {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 10) {
                    Text("Тасымалдаушы кабинеті")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(.white)
                        .accessibilityAddTraits(.isHeader)

                    Spacer(minLength: 8)

                    if let truck = verifiedTruck, truck.verified == true {
                        HStack(spacing: 5) {
                            Image(systemName: "checkmark.seal.fill")
                                .font(.caption2)
                            Text(verbatim: truck.plate)
                                .font(.caption.weight(.bold))
                        }
                        .foregroundStyle(LogisticsTint.panel)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Color(red: 0.78, green: 0.94, blue: 0.93), in: Capsule())
                    } else {
                        HStack(spacing: 5) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .font(.caption2)
                            Text("Машина не подтверждена")
                                .font(.caption2.weight(.bold))
                        }
                        .foregroundStyle(Color(red: 0.45, green: 0.16, blue: 0.05))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Color(red: 1.0, green: 0.88, blue: 0.76), in: Capsule())
                    }
                }

                Text(
                    isDriverVerifiedForOrders
                        ? "Жаңа өтінімдерді қарап, рейс бағасын ұсыныңыз."
                        : "Без подтверждения машины водитель не может брать заказы. Загрузите документы в разделе «Мой транспорт»."
                )
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.88))

                Button {
                    vehicle = true
                } label: {
                    HStack(spacing: 8) {
                        Text("Мой транспорт")
                            .font(.body.weight(.semibold))
                        Image(systemName: "arrow.right")
                            .font(.subheadline.weight(.bold))
                    }
                    .foregroundStyle(LogisticsTint.panel)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background(.white, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .shadow(color: .black.opacity(0.14), radius: 8, x: 0, y: 4)
                }
                .buttonStyle(.plain)
                .padding(.top, 2)
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                ZStack {
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .fill(LogisticsTint.heroGradient)

                    Circle()
                        .fill(LogisticsTint.primaryBright.opacity(0.35))
                        .frame(width: 130, height: 130)
                        .blur(radius: 30)
                        .offset(x: 115, y: 45)
                }
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            }
            .shadow(color: LogisticsTint.panel.opacity(colorScheme == .dark ? 0.35 : 0.16), radius: 14, x: 0, y: 8)
        }
    }
}

extension FreightRequest: Hashable {
    static func == (lhs: FreightRequest, rhs: FreightRequest) -> Bool {
        lhs.id == rhs.id && lhs.version == rhs.version && lhs.status == rhs.status
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
        hasher.combine(version)
        hasher.combine(status)
    }
}

struct WorkspaceRequestCard: View {
    let request: FreightRequest
    let driver: Bool
    var canTakeOrders: Bool = true
    @Environment(\.colorScheme) private var colorScheme

    private var statusTint: Color {
        if request.status == .dispute { return .red }
        if request.status == .cancelled { return .secondary }
        if request.status == .published { return .orange }
        return LogisticsTint.control(in: colorScheme)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(verbatim: request.displayTrackNumber)
                        .font(.caption.weight(.bold).monospaced())
                        .foregroundStyle(LogisticsTint.control(in: colorScheme))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(LogisticsTint.primary.opacity(0.11), in: RoundedRectangle(cornerRadius: 6, style: .continuous))

                    HStack(spacing: 6) {
                        Text(InterfaceText.value(request.from_city))
                            .font(.headline.weight(.bold))
                            .foregroundStyle(.primary)
                        Image(systemName: "arrow.right")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(LogisticsTint.control(in: colorScheme))
                            .accessibilityHidden(true)
                        Text(InterfaceText.value(request.to_city))
                            .font(.headline.weight(.bold))
                            .foregroundStyle(.primary)
                    }

                    Text(request.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary.opacity(0.86))
                }

                Spacer(minLength: 8)

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.secondary)
                    .frame(width: 28, height: 28)
                    .background(LogisticsTint.recessed(in: colorScheme), in: Circle())
                    .accessibilityHidden(true)
            }

            HStack(spacing: 6) {
                Text("\(request.weight_kg, specifier: "%.0f") кг")
                Text(verbatim: "•")
                Text(request.body.title)
                Text(verbatim: "•")
                Text(request.loading.title)
            }
            .font(.caption.weight(.medium))
            .foregroundStyle(.secondary)

            Divider().opacity(0.55)

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) {
                    state
                    Spacer(minLength: 8)
                    trailing
                }
                VStack(alignment: .leading, spacing: 8) {
                    state
                    trailing
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LogisticsTint.card(in: colorScheme),
            in: RoundedRectangle(cornerRadius: 24, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(LogisticsTint.cardBorder(in: colorScheme), lineWidth: 1)
        }
        .shadow(color: .black.opacity(colorScheme == .dark ? 0 : 0.035), radius: 12, x: 0, y: 5)
    }

    private var state: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(statusTint)
                .frame(width: 7, height: 7)
                .accessibilityHidden(true)
            Text(request.status.title)
                .font(.caption.weight(.bold))
                .foregroundStyle(statusTint)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(statusTint.opacity(0.13), in: Capsule())
        .overlay {
            Capsule().strokeBorder(statusTint.opacity(0.24), lineWidth: 1)
        }
    }

    @ViewBuilder
    private var trailing: some View {
        if let price = request.agreed_price {
            Text(FreightMoney.format(price))
                .font(.callout.weight(.black).monospacedDigit())
                .foregroundStyle(.primary)
        } else if driver && request.biddingOpen {
            if canTakeOrders {
                HStack(spacing: 4) {
                    Text("Предложить цену рейса")
                    Image(systemName: "arrow.right")
                        .font(.caption2.weight(.bold))
                }
                .font(.caption.weight(.bold))
                .foregroundStyle(LogisticsTint.control(in: colorScheme))
            } else {
                HStack(spacing: 4) {
                    Image(systemName: "lock.fill")
                        .font(.caption2)
                    Text("Машина не подтверждена")
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            }
        }
    }
}
