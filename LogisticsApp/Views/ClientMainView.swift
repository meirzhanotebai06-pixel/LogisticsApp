import SwiftUI
import MapKit

struct ClientMainView: View {
    @EnvironmentObject var authService: AuthService
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var colorScheme
    @StateObject private var orderService = OrderService()
    @StateObject private var freightService = FreightService()

    @State private var searchText = ""
    @State private var isSearchingTrack = false
    @State private var showNewOrderSheet = false
    @State private var showTariffsSheet = false
    @State private var showMapSheet = false
    @State private var showProfileSheet = false
    @State private var showSettingsSheet = false
    @State private var showAllCompletedSheet = false
    @State private var showSearchAlert = false
    @State private var showLogoutAlert = false
    @State private var selectedOrder: Order?
    @State private var selectedFreightRequest: FreightRequest?
    @State private var selectedOrderForMap: Order?

    private var activeOrders: [Order] {
        orderService.orders.filter { $0.orderStatus.isActive }
    }

    private var completedOrders: [Order] {
        orderService.orders.filter { $0.orderStatus == .delivered || $0.orderStatus == .cancelled }
    }

    private var userInitial: String {
        let trimmed = (authService.currentUser?.name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.first.map { String($0).uppercased() } ?? "A"
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                topHeaderBar

                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        trackingSearchCard
                        quickActionsGrid
                        freightRequests
                        activeOrdersSection
                        completedOrdersSection
                        supportBanner
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 16)
                    .padding(.bottom, 24)
                }
                .scrollIndicators(.hidden)
                .scrollDismissesKeyboard(.interactively)
            }
            .background(LogisticsTint.canvas(in: colorScheme).ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 0) {
                    Divider().opacity(0.4)
                    AccessSubmit(title: "Создать грузовую заявку", busy: false, icon: "plus") {
                        showNewOrderSheet = true
                    }
                    .accessibilityIdentifier("freight.create")
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                }
                .background(.ultraThinMaterial)
            }
            .navigationDestination(item: $selectedFreightRequest) { request in
                FreightDetailView(request: request)
            }
            .sheet(isPresented: $showNewOrderSheet, onDismiss: {
                Task { await freightService.load() }
            }) {
                NewOrderView()
            }
            .sheet(isPresented: $showTariffsSheet) {
                TariffsView()
            }
            .sheet(isPresented: $showMapSheet) {
                MapView()
            }
            .sheet(isPresented: $showProfileSheet) {
                ProfileView()
                    .environmentObject(authService)
            }
            .sheet(isPresented: $showSettingsSheet) {
                SettingsView()
                    .environmentObject(authService)
            }
            .sheet(isPresented: $showAllCompletedSheet) {
                ClientCompletedOrdersView(
                    orders: completedOrders,
                    onSelectOrder: { order in
                        showAllCompletedSheet = false
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                            selectedOrder = order
                        }
                    },
                    onShowRoute: { order in
                        showAllCompletedSheet = false
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                            selectedOrderForMap = order
                        }
                    }
                )
            }
            .sheet(item: $selectedOrder) { order in
                ClientOrderDetailView(order: order, orderService: orderService)
                    .environmentObject(authService)
            }
            .sheet(item: $selectedOrderForMap) { order in
                OrderRouteMapView(order: order)
            }
            .alert("Тапсырыс табылмады", isPresented: $showSearchAlert) {
                Button("OK", role: .cancel) { }
            } message: {
                Text("Бұл трек-номермен тапсырыс табылмады")
            }
            .alert("Қате", isPresented: Binding(
                get: { orderService.errorMessage != nil },
                set: { if !$0 { orderService.errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) { orderService.errorMessage = nil }
            } message: {
                Text(orderService.errorMessage ?? "")
            }
            .alert("Жүйеден шығу", isPresented: $showLogoutAlert) {
                Button("Бас тарту", role: .cancel) { }
                Button("Шығу", role: .destructive) {
                    authService.logout()
                }
            } message: {
                Text("Сіз шынымен жүйеден шығғыңыз келе ме?")
            }
            .onAppear {
                if let clientId = authService.currentUser?.id {
                    orderService.listenToClientOrders(clientId: clientId)
                }
                freightService.startRealtime()
            }
            .onDisappear {
                orderService.stopListening()
                freightService.stopRealtime()
            }
            .task { await freightService.load() }
            .refreshable { await freightService.load() }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { Task { await freightService.load() } }
            }
        }
    }

    // MARK: - Top Header Bar

    private var topHeaderBar: some View {
        HStack(spacing: 12) {
            Button {
                showProfileSheet = true
            } label: {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(LogisticsTint.heroGradient)
                        .frame(width: 38, height: 38)

                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(LogisticsTint.card(in: colorScheme))
                        .frame(width: 34, height: 34)

                    Text(verbatim: userInitial)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(LogisticsTint.control(in: colorScheme))
                }
                .frame(minWidth: 44, minHeight: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Жеке кабинет"))

            VStack(alignment: .leading, spacing: 2) {
                Text("Басты бет")
                    .font(.headline.weight(.heavy))
                    .accessibilityAddTraits(.isHeader)

                HStack(spacing: 5) {
                    Circle()
                        .fill(LogisticsTint.control(in: colorScheme))
                        .frame(width: 6, height: 6)
                        .accessibilityHidden(true)
                    Text("Желіде белсенді")
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            Menu {
                Button {
                    showProfileSheet = true
                } label: {
                    Label("Жеке кабинет", systemImage: "person")
                }
                Button {
                    showSettingsSheet = true
                } label: {
                    Label("Баптаулар", systemImage: "gearshape")
                }
                Button(role: .destructive) {
                    showLogoutAlert = true
                } label: {
                    Label("Жүйеден шығу", systemImage: "rectangle.portrait.and.arrow.right")
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(.primary)
                    .frame(width: 38, height: 38)
                    .background(LogisticsTint.recessed(in: colorScheme), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(LogisticsTint.cardBorder(in: colorScheme), lineWidth: 1)
                    }
                    .frame(minWidth: 44, minHeight: 44)
            }
            .accessibilityLabel(Text("Жұмыс мәзірі"))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(
            LogisticsTint.card(in: colorScheme).opacity(0.92)
                .overlay(alignment: .bottom) {
                    Divider().opacity(0.5)
                }
        )
    }

    // MARK: - Tracking Search Card

    private var trackingSearchCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle")
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(LogisticsTint.control(in: colorScheme))
                        .frame(width: 24, height: 24)
                        .background(LogisticsTint.primary.opacity(0.12), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                        .accessibilityHidden(true)

                    Text("Жіберілімді қадағалау")
                        .font(.caption.weight(.bold))
                        .textCase(.uppercase)
                        .tracking(0.4)
                }

                Spacer()

                Text("Трек-номері")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(LogisticsTint.control(in: colorScheme))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(LogisticsTint.primary.opacity(0.12), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            }

            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)

                TextField("Мысалы: KZ123456789", text: $searchText)
                    .font(.subheadline.weight(.semibold))
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .submitLabel(.search)
                    .onSubmit(searchShipment)

                Button(action: searchShipment) {
                    Group {
                        if isSearchingTrack {
                            ProgressView()
                                .tint(.white)
                        } else {
                            HStack(spacing: 5) {
                                Text("Іздеу")
                                    .font(.caption.weight(.bold))
                                Image(systemName: "arrow.right")
                                    .font(.caption2.weight(.bold))
                            }
                        }
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 36)
                    .background(
                        searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                            ? LogisticsTint.primary.opacity(0.38)
                            : LogisticsTint.primary,
                        in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                    )
                }
                .buttonStyle(.plain)
                .frame(minHeight: 44)
                .disabled(isSearchingTrack || searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(.leading, 12)
            .padding(.trailing, 6)
            .padding(.vertical, 4)
            .background(LogisticsTint.recessed(in: colorScheme), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(LogisticsTint.cardBorder(in: colorScheme), lineWidth: 1)
            }
        }
        .padding(16)
        .background(LogisticsTint.card(in: colorScheme), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(LogisticsTint.cardBorder(in: colorScheme), lineWidth: 1)
        }
        .shadow(color: .black.opacity(colorScheme == .dark ? 0 : 0.03), radius: 10, x: 0, y: 4)
    }

    // MARK: - Quick Actions

    private var quickActionsGrid: some View {
        HStack(spacing: 10) {
            ActionButton(
                title: "Жаңа",
                subtitle: "Жіберілім қосу",
                icon: "plus",
                iconColors: [LogisticsTint.primaryBright, LogisticsTint.primary]
            ) {
                showNewOrderSheet = true
            }
            .accessibilityIdentifier("freight.create.quick")

            ActionButton(
                title: "Карта",
                subtitle: "Онлайн бақылау",
                icon: "map",
                iconColors: [Color(red: 0.12, green: 0.32, blue: 0.40), LogisticsTint.panel]
            ) {
                showMapSheet = true
            }

            ActionButton(
                title: "Тарифтер",
                subtitle: "Баға есебі",
                icon: "dollarsign.circle",
                iconColors: [Color(red: 0.09, green: 0.46, blue: 0.44), Color(red: 0.03, green: 0.30, blue: 0.33)]
            ) {
                showTariffsSheet = true
            }
        }
    }

    // MARK: - Freight Requests Section

    private var freightRequests: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center) {
                HStack(spacing: 8) {
                    Text("Заявки")
                        .font(.headline.weight(.heavy))
                        .accessibilityAddTraits(.isHeader)

                    if !freightService.requests.isEmpty {
                        Text("\(freightService.requests.count)")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(LogisticsTint.primary, in: Capsule())
                    }
                }

                Spacer()
            }

            if let error = freightService.error {
                VStack(alignment: .leading, spacing: 8) {
                    Text(error).font(.subheadline).foregroundStyle(.secondary)
                    Button("Повторить загрузку") { Task { await freightService.load() } }
                        .font(.subheadline.weight(.semibold))
                        .tint(LogisticsTint.control(in: colorScheme))
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(LogisticsTint.card(in: colorScheme), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            } else if freightService.busy && freightService.requests.isEmpty {
                ProgressView("Загрузка заявок…")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
            } else if freightService.requests.isEmpty {
                Text("Заявок пока нет")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 4)
            }

            LazyVStack(spacing: 12) {
                ForEach(freightService.requests) { request in
                    NavigationLink {
                        FreightDetailView(request: request)
                    } label: {
                        WorkspaceRequestCard(request: request, driver: false)
                    }
                    .buttonStyle(.plain)
                }
            }

            if freightService.hasMore {
                Button("Загрузить следующие заявки") {
                    Task { await freightService.load(reset: false) }
                }
                .font(.subheadline.weight(.semibold))
                .tint(LogisticsTint.control(in: colorScheme))
                .disabled(freightService.busy)
            }
        }
    }

    // MARK: - Active Orders Section

    private var activeOrdersSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                HStack(spacing: 8) {
                    Text("Белсенді тапсырыстар")
                        .font(.headline.weight(.heavy))

                    if !activeOrders.isEmpty {
                        Text("\(activeOrders.count)")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(LogisticsTint.primary, in: Capsule())
                    }
                }

                Spacer()

                if !completedOrders.isEmpty {
                    Button {
                        showAllCompletedSheet = true
                    } label: {
                        HStack(spacing: 3) {
                            Text("Барлығы")
                            Image(systemName: "chevron.right")
                                .font(.caption2.weight(.bold))
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(LogisticsTint.control(in: colorScheme))
                    }
                    .buttonStyle(.plain)
                }
            }

            if orderService.isLoading && orderService.orders.isEmpty {
                ProgressView("Жүктелуде...")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 28)
            } else if activeOrders.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "shippingbox")
                        .font(.system(size: 38))
                        .foregroundStyle(LogisticsTint.control(in: colorScheme).opacity(0.65))

                    Text("Белсенді тапсырыс жоқ")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)

                    Text("Жаңа тапсырыс жасау үшін төмендегі батырманы басыңыз")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 24)
                .padding(.horizontal, 16)
                .background(LogisticsTint.card(in: colorScheme), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(LogisticsTint.cardBorder(in: colorScheme), lineWidth: 1)
                }
            } else {
                ForEach(activeOrders) { order in
                    ClientOrderCard(
                        order: order,
                        onTap: { selectedOrder = order },
                        onShowRoute: { selectedOrderForMap = order }
                    )
                }
            }
        }
    }

    // MARK: - Completed Orders Section

    @ViewBuilder
    private var completedOrdersSection: some View {
        if !completedOrders.isEmpty {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    HStack(spacing: 8) {
                        Text("Тарих және аяқталғандар")
                            .font(.headline.weight(.heavy))

                        Text("\(completedOrders.count)")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(LogisticsTint.panel, in: Capsule())
                    }

                    Spacer()

                    if completedOrders.count > 3 {
                        Button("Барлығын көру (\(completedOrders.count))") {
                            showAllCompletedSheet = true
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(LogisticsTint.control(in: colorScheme))
                    }
                }

                ForEach(completedOrders.prefix(3)) { order in
                    ClientOrderCard(
                        order: order,
                        onTap: { selectedOrder = order },
                        onShowRoute: { selectedOrderForMap = order }
                    )
                }
            }
        }
    }

    // MARK: - Support Banner

    private var supportBanner: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                Text("Жедел көмек")
                    .font(.caption2.weight(.bold))
                    .textCase(.uppercase)
                    .tracking(0.6)
                    .foregroundStyle(.white.opacity(0.76))

                Text("Сұрақтарыңыз бар ма?")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)

                Text("Қолдау қызметі 24/7 жауап беруге дайын")
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.88))
            }

            Spacer(minLength: 8)

            Button {
                ContactHelper.openWhatsApp(
                    phone: "+77770000000",
                    message: InterfaceText.value("Сәлеметсіз бе! LogisticsApp бойынша сұрағым бар.")
                )
            } label: {
                Text("Чатқа жазу")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(LogisticsTint.panel)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 38)
                    .background(.white, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)
            .frame(minHeight: 44)
        }
        .padding(16)
        .background(LogisticsTint.heroGradient, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: LogisticsTint.panel.opacity(colorScheme == .dark ? 0.3 : 0.12), radius: 10, x: 0, y: 5)
    }

    private func searchShipment() {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty, !isSearchingTrack else { return }

        if let foundLegacy = orderService.searchOrder(byTrackNumber: query) {
            selectedOrder = foundLegacy
            searchText = ""
            return
        }

        isSearchingTrack = true
        Task {
            defer { isSearchingTrack = false }
            if let foundFreight = await freightService.findRequestByTrackNumber(query) {
                selectedFreightRequest = foundFreight
                searchText = ""
            } else {
                showSearchAlert = true
            }
        }
    }
}

// MARK: - Completed Orders Sheet

private struct ClientCompletedOrdersView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    let orders: [Order]
    let onSelectOrder: (Order) -> Void
    let onShowRoute: (Order) -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 14) {
                    ForEach(orders) { order in
                        ClientOrderCard(
                            order: order,
                            onTap: { onSelectOrder(order) },
                            onShowRoute: { onShowRoute(order) }
                        )
                    }
                }
                .padding()
            }
            .background(LogisticsTint.canvas(in: colorScheme).ignoresSafeArea())
            .navigationTitle("Аяқталған тапсырыстар")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Жабу") { dismiss() }
                }
            }
        }
    }
}

// MARK: - Client Order Card (Stitch Redesign)

struct ClientOrderCard: View {
    let order: Order
    let onTap: () -> Void
    let onShowRoute: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    private var statusAccent: Color {
        switch order.orderStatus {
        case .accepted: LogisticsTint.control(in: colorScheme)
        case .inTransit: .orange
        case .atCustoms: .yellow
        case .delivered: LogisticsTint.control(in: colorScheme)
        case .cancelled: .red
        }
    }

    private var driverInitials: String {
        guard let name = order.driverName else { return "" }
        let parts = name.split(separator: " ").prefix(2)
        let joined = parts.compactMap { $0.first.map(String.init) }.joined()
        return joined.isEmpty ? "Ж" : joined.uppercased()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Button(action: onTap) {
                VStack(alignment: .leading, spacing: 14) {
                    // Header row: Track Number + Tariff + Timestamp + Status Pill
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .top, spacing: 10) {
                            headerIdentity
                            Spacer(minLength: 8)
                            statusBadge
                        }
                        VStack(alignment: .leading, spacing: 8) {
                            headerIdentity
                            statusBadge
                        }
                    }

                    Divider().opacity(0.5)

                    // Route Timeline + Interactive Map Tile
                    HStack(alignment: .top, spacing: 12) {
                        routeTimeline
                        Spacer(minLength: 8)
                        miniMapButton
                    }

                    // Active Progress Bar
                    if order.orderStatus.isActive {
                        VStack(spacing: 6) {
                            HStack {
                                Label(order.orderStatus.title, systemImage: "bolt.fill")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(LogisticsTint.control(in: colorScheme))
                                Spacer()
                                Text("\(Int(order.orderStatus.progress * 100))%")
                                    .font(.caption.weight(.bold).monospacedDigit())
                                    .foregroundStyle(statusAccent)
                            }
                            ProgressBar(progress: order.orderStatus.progress)
                                .accessibilityLabel(Text(order.orderStatus.title))
                        }
                        .padding(.top, 2)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            // Driver Strip
            if let driverName = order.driverName, !driverName.isEmpty {
                Divider().opacity(0.5)
                HStack(spacing: 10) {
                    ZStack(alignment: .bottomTrailing) {
                        Circle()
                            .fill(LogisticsTint.primary.opacity(0.14))
                            .frame(width: 36, height: 36)
                            .overlay {
                                Text(verbatim: driverInitials)
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(LogisticsTint.control(in: colorScheme))
                            }
                        Circle()
                            .fill(LogisticsTint.primary)
                            .frame(width: 10, height: 10)
                            .overlay(Circle().strokeBorder(LogisticsTint.card(in: colorScheme), lineWidth: 2))
                    }
                    .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 1) {
                        Text("Жеткізуші")
                            .font(.system(size: 10, weight: .bold))
                            .textCase(.uppercase)
                            .foregroundStyle(.secondary)
                        Text(driverName)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.primary)
                    }

                    Spacer()

                    if let phone = order.driverPhone, !phone.isEmpty {
                        HStack(spacing: 6) {
                            Button {
                                ContactHelper.call(phone: phone)
                            } label: {
                                Image(systemName: "phone.fill")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(LogisticsTint.control(in: colorScheme))
                                    .frame(width: 34, height: 34)
                                    .background(LogisticsTint.primary.opacity(0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(Text("Қоңырау шалу"))

                            Button {
                                ContactHelper.openWhatsApp(
                                    phone: phone,
                                    message: "Сәлеметсіз бе! Менің тапсырысым туралы сұрағым бар (Трек-номер: \(order.trackNumber))"
                                )
                            } label: {
                                Image(systemName: "bubble.left.and.bubble.right")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.primary)
                                    .frame(width: 34, height: 34)
                                    .background(LogisticsTint.recessed(in: colorScheme), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(Text("WhatsApp арқылы жазу"))
                        }
                    }
                }
            }

            Divider().opacity(0.5)

            // Meta Chips & Total Cost
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: 8) {
                    metaChips
                    Spacer(minLength: 8)
                    totalPrice
                }
                VStack(alignment: .leading, spacing: 8) {
                    metaChips
                    totalPrice
                }
            }
        }
        .padding(18)
        .background(
            LogisticsTint.card(in: colorScheme),
            in: RoundedRectangle(cornerRadius: 24, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(LogisticsTint.cardBorder(in: colorScheme), lineWidth: 1)
        }
        .shadow(color: .black.opacity(colorScheme == .dark ? 0 : 0.045), radius: 14, x: 0, y: 6)
    }

    private var headerIdentity: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Text(order.trackNumber)
                    .font(.headline.weight(.black).monospacedDigit())
                    .foregroundStyle(.primary)

                Text(LocalizedStringKey(order.displayTariffType))
                    .font(.system(size: 10, weight: .bold))
                    .textCase(.uppercase)
                    .foregroundStyle(LogisticsTint.control(in: colorScheme))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(LogisticsTint.primary.opacity(0.11), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            }

            HStack(spacing: 4) {
                Image(systemName: "clock")
                    .font(.caption2)
                    .accessibilityHidden(true)
                Text(order.createdAt.formattedShortDateTime())
                    .font(.caption)
            }
            .foregroundStyle(.secondary)
        }
    }

    private var statusBadge: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(statusAccent)
                .frame(width: 7, height: 7)
                .accessibilityHidden(true)
            Text(order.orderStatus.title)
                .font(.caption.weight(.bold))
                .foregroundStyle(statusAccent)
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 6)
        .background(statusAccent.opacity(0.12), in: Capsule())
        .overlay {
            Capsule().strokeBorder(statusAccent.opacity(0.22), lineWidth: 1)
        }
        .fixedSize(horizontal: true, vertical: false)
    }

    private var routeTimeline: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 4) {
                ZStack {
                    Circle()
                        .strokeBorder(LogisticsTint.primary, lineWidth: 2)
                        .frame(width: 14, height: 14)
                    Circle()
                        .fill(LogisticsTint.primary)
                        .frame(width: 6, height: 6)
                }
                .padding(.top, 3)

                RoundedRectangle(cornerRadius: 1)
                    .fill(
                        LinearGradient(
                            colors: [LogisticsTint.primary, LogisticsTint.primary.opacity(0.35), statusAccent],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: 2)
                    .frame(minHeight: 34)

                ZStack {
                    Circle()
                        .strokeBorder(statusAccent, lineWidth: 2)
                        .frame(width: 14, height: 14)
                    Circle()
                        .fill(statusAccent)
                        .frame(width: 6, height: 6)
                }
            }
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Қайдан")
                        .font(.system(size: 10, weight: .bold))
                        .textCase(.uppercase)
                        .foregroundStyle(.secondary)
                    Text(order.fromAddress)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.primary)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text("Қайда")
                        .font(.system(size: 10, weight: .bold))
                        .textCase(.uppercase)
                        .foregroundStyle(.secondary)
                    Text(order.toAddress)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.primary)
                }
            }
        }
    }

    private var miniMapButton: some View {
        Button(action: onShowRoute) {
            VStack(alignment: .trailing, spacing: 5) {
                ZStack(alignment: .bottomTrailing) {
                    Canvas { ctx, size in
                        let gridColor = LogisticsTint.primary.opacity(0.18)
                        for ratio in [0.25, 0.55, 0.82] {
                            var h = Path()
                            h.move(to: CGPoint(x: 0, y: size.height * ratio))
                            h.addLine(to: CGPoint(x: size.width, y: size.height * ratio))
                            ctx.stroke(h, with: .color(gridColor), lineWidth: 1)
                        }
                        for ratio in [0.28, 0.65] {
                            var v = Path()
                            v.move(to: CGPoint(x: size.width * ratio, y: 0))
                            v.addLine(to: CGPoint(x: size.width * ratio, y: size.height))
                            ctx.stroke(v, with: .color(gridColor), lineWidth: 1)
                        }
                        var route = Path()
                        route.move(to: CGPoint(x: size.width * 0.16, y: size.height * 0.78))
                        route.addQuadCurve(
                            to: CGPoint(x: size.width * 0.84, y: size.height * 0.22),
                            control: CGPoint(x: size.width * 0.45, y: size.height * 0.34)
                        )
                        ctx.stroke(
                            route,
                            with: .color(LogisticsTint.control(in: colorScheme)),
                            style: StrokeStyle(lineWidth: 2.5, lineCap: .round, dash: [4, 3])
                        )
                    }
                    .frame(width: 74, height: 74)
                    .background(
                        LogisticsTint.primary.opacity(colorScheme == .dark ? 0.16 : 0.08),
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(LogisticsTint.primary.opacity(0.18), lineWidth: 1)
                    }

                    Image(systemName: "map")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 26, height: 26)
                        .background(LogisticsTint.primary, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .padding(6)
                }

                Text("Картадан ашу")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(LogisticsTint.control(in: colorScheme))
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Карта"))
    }

    private var metaChips: some View {
        HStack(spacing: 8) {
            HStack(spacing: 5) {
                Image(systemName: "shippingbox")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(LogisticsTint.control(in: colorScheme))
                Text(LocalizedStringKey(order.displayPackageType))
                    .font(.caption.weight(.bold))
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .background(LogisticsTint.recessed(in: colorScheme), in: RoundedRectangle(cornerRadius: 9, style: .continuous))

            HStack(spacing: 5) {
                Image(systemName: "scalemass")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(LogisticsTint.control(in: colorScheme))
                Text("\(order.weight, specifier: "%.1f") кг")
                    .font(.caption.weight(.bold).monospacedDigit())
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .background(LogisticsTint.recessed(in: colorScheme), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        }
    }

    private var totalPrice: some View {
        VStack(alignment: .trailing, spacing: 1) {
            Text("Құны")
                .font(.system(size: 10, weight: .bold))
                .textCase(.uppercase)
                .foregroundStyle(.secondary)
            Text(order.price.formattedTenge(currency: order.currency))
                .font(.callout.weight(.heavy).monospacedDigit())
                .foregroundStyle(LogisticsTint.control(in: colorScheme))
        }
    }
}

// MARK: - Progress Bar

struct ProgressBar: View {
    let progress: CGFloat
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        GeometryReader { geometry in
            let clamped = min(max(progress, 0.06), 1.0)
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(LogisticsTint.primary.opacity(colorScheme == .dark ? 0.22 : 0.12))
                    .frame(height: 8)

                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [LogisticsTint.panel, LogisticsTint.primary, LogisticsTint.primaryBright],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: geometry.size.width * clamped, height: 8)
                    .overlay(alignment: .trailing) {
                        Circle()
                            .fill(.white)
                            .frame(width: 5, height: 5)
                            .padding(.trailing, 2)
                    }
            }
        }
        .frame(height: 8)
    }
}

// MARK: - Order Route Map View

struct OrderRouteMapView: View {
    let order: Order
    @Environment(\.dismiss) private var dismiss
    @State private var cameraPosition: MapCameraPosition

    private let fromCoord: CLLocationCoordinate2D
    private let toCoord: CLLocationCoordinate2D

    init(order: Order) {
        self.order = order
        let from = CitiesDatabase.getCoordinate(cityName: order.fromAddress)
            ?? CLLocationCoordinate2D(latitude: 43.2380, longitude: 76.8829)
        let to = CitiesDatabase.getCoordinate(cityName: order.toAddress)
            ?? CLLocationCoordinate2D(latitude: 51.1694, longitude: 71.4491)
        self.fromCoord = from
        self.toCoord = to

        let centerLat = (from.latitude + to.latitude) / 2
        let centerLon = (from.longitude + to.longitude) / 2
        let latDelta = abs(from.latitude - to.latitude) * 1.5
        let lonDelta = abs(from.longitude - to.longitude) * 1.5

        _cameraPosition = State(
            initialValue: .region(
                MKCoordinateRegion(
                    center: CLLocationCoordinate2D(latitude: centerLat, longitude: centerLon),
                    span: MKCoordinateSpan(latitudeDelta: max(latDelta, 2.0), longitudeDelta: max(lonDelta, 2.0))
                )
            )
        )
    }

    private var polylinePoints: [CLLocationCoordinate2D] {
        if let driverLoc = order.driverLocation {
            return [fromCoord, driverLoc.coordinate, toCoord]
        }
        return [fromCoord, toCoord]
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .top) {
                Map(position: $cameraPosition) {
                    Marker(order.fromAddress, systemImage: "circle.fill", coordinate: fromCoord)
                        .tint(LogisticsTint.primary)

                    if let driverLoc = order.driverLocation {
                        Annotation("Жеткізуші", coordinate: driverLoc.coordinate) {
                            Image(systemName: "box.truck.fill")
                                .padding(8)
                                .background(LogisticsTint.primary)
                                .foregroundColor(.white)
                                .clipShape(Circle())
                                .shadow(radius: 3)
                        }
                    }

                    Marker(order.toAddress, systemImage: "mappin.circle.fill", coordinate: toCoord)
                        .tint(.orange)

                    MapPolyline(coordinates: polylinePoints)
                        .stroke(LogisticsTint.primary, lineWidth: 4)
                }
                .ignoresSafeArea()

                VStack {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Маршрут")
                                .font(.headline)
                            Text(order.route)
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                            if order.distanceKm > 0 {
                                Text("\(order.distanceKm) км")
                                    .font(.caption.weight(.semibold))
                                    .foregroundColor(LogisticsTint.primary)
                            }
                        }

                        Spacer()

                        Text(order.orderStatus.title)
                            .font(.caption)
                            .fontWeight(.semibold)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(order.orderStatus.color.opacity(0.15))
                            .foregroundColor(order.orderStatus.color)
                            .cornerRadius(12)
                    }
                    .padding()
                    .background(Color(.secondarySystemGroupedBackground))
                    .cornerRadius(16)
                    .shadow(color: .black.opacity(0.08), radius: 8, x: 0, y: 4)
                    .padding()

                    Spacer()
                }
            }
            .navigationTitle("Маршрут")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Жабу") { dismiss() }
                }
            }
        }
    }
}

// MARK: - Client Order Detail View

struct ClientOrderDetailView: View {
    let order: Order
    @ObservedObject var orderService: OrderService
    @EnvironmentObject var authService: AuthService
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    @State private var showCancelConfirmation = false
    @State private var showReviewSheet = false
    @State private var reviewSubmitted = false
    @State private var isCancelling = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    VStack(spacing: 8) {
                        Text("Трек-номер")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Text(order.trackNumber)
                            .font(.title2)
                            .fontWeight(.bold)
                        Text(order.price.formattedTenge(currency: order.currency))
                            .font(.headline)
                            .foregroundColor(LogisticsTint.control(in: colorScheme))
                    }
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(
                        LinearGradient(
                            gradient: Gradient(colors: [LogisticsTint.primary.opacity(0.14), LogisticsTint.primary.opacity(0.05)]),
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .cornerRadius(16)

                    // Status & Timeline
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Статус")
                            .font(.headline)

                        HStack {
                            Text(order.orderStatus.title)
                                .font(.title3)
                                .fontWeight(.semibold)
                                .foregroundColor(order.orderStatus.color)

                            Spacer()

                            Image(systemName: order.orderStatus.icon)
                                .font(.title)
                                .foregroundColor(order.orderStatus.color)
                        }
                        .padding()
                        .background(order.orderStatus.color.opacity(0.1))
                        .cornerRadius(12)

                        if order.orderStatus != .cancelled {
                            OrderProgressView(status: order.status)
                        }

                        if !order.statusHistory.isEmpty {
                            Divider()
                            Text("Өзгерістер тарихы")
                                .font(.subheadline)
                                .fontWeight(.semibold)

                            ForEach(order.statusHistory) { event in
                                HStack(alignment: .top, spacing: 10) {
                                    Circle()
                                        .fill(event.orderStatus.color)
                                        .frame(width: 8, height: 8)
                                        .padding(.top, 6)

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(event.orderStatus.title)
                                            .font(.subheadline)
                                            .fontWeight(.medium)
                                        if let note = event.note, !note.isEmpty {
                                            Text(note)
                                                .font(.caption)
                                                .foregroundColor(.secondary)
                                        }
                                    }

                                    Spacer()

                                    Text(event.timestamp.formattedShortDateTime())
                                        .font(.caption2)
                                        .foregroundColor(.secondary)
                                }
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    .background(Color(.secondarySystemGroupedBackground))
                    .cornerRadius(16)

                    // Route
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Маршрут")
                            .font(.headline)

                        HStack(spacing: 12) {
                            VStack(spacing: 8) {
                                Circle()
                                    .fill(LogisticsTint.primary)
                                    .frame(width: 14, height: 14)
                                Rectangle()
                                    .fill(Color.gray.opacity(0.3))
                                    .frame(width: 2, height: 40)
                                Circle()
                                    .fill(Color.orange)
                                    .frame(width: 14, height: 14)
                            }

                            VStack(alignment: .leading, spacing: 32) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Қайдан")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                    Text(order.fromAddress)
                                        .font(.subheadline)
                                        .fontWeight(.medium)
                                }

                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Қайда")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                    Text(order.toAddress)
                                        .font(.subheadline)
                                        .fontWeight(.medium)
                                }
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    .background(Color(.secondarySystemGroupedBackground))
                    .cornerRadius(16)

                    // Driver info
                    if let driverName = order.driverName {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Жеткізуші")
                                .font(.headline)

                            HStack {
                                Image(systemName: "person.circle.fill")
                                    .font(.system(size: 50))
                                    .foregroundColor(LogisticsTint.control(in: colorScheme))

                                VStack(alignment: .leading, spacing: 4) {
                                    Text(driverName)
                                        .font(.subheadline)
                                        .fontWeight(.semibold)
                                    Text("Жеткізуші")
                                        .font(.caption)
                                        .foregroundColor(.secondary)

                                    if let phone = order.driverPhone {
                                        Text(phone)
                                            .font(.caption)
                                            .foregroundColor(LogisticsTint.control(in: colorScheme))
                                    }
                                }

                                Spacer()
                            }

                            if let phone = order.driverPhone {
                                HStack(spacing: 12) {
                                    Button {
                                        ContactHelper.call(phone: phone)
                                    } label: {
                                        HStack {
                                            Image(systemName: "phone.fill")
                                            Text("Қоңырау шалу")
                                        }
                                        .frame(maxWidth: .infinity)
                                        .padding()
                                        .background(LogisticsTint.primary)
                                        .foregroundColor(.white)
                                        .cornerRadius(12)
                                    }

                                    Button {
                                        ContactHelper.openWhatsApp(
                                            phone: phone,
                                            message: "Сәлеметсіз бе! Менің тапсырысым туралы сұрағым бар (Трек-номер: \(order.trackNumber))"
                                        )
                                    } label: {
                                        HStack {
                                            Image(systemName: "message.fill")
                                            Text("WhatsApp")
                                        }
                                        .frame(maxWidth: .infinity)
                                        .padding()
                                        .background(Color(red: 0.15, green: 0.68, blue: 0.38))
                                        .foregroundColor(.white)
                                        .cornerRadius(12)
                                    }
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
                        .background(Color(.secondarySystemGroupedBackground))
                        .cornerRadius(16)
                    }

                    // Package details
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Пакет туралы")
                            .font(.headline)

                        VStack(alignment: .leading, spacing: 8) {
                            DetailRowClient(icon: "shippingbox", label: "Түрі", value: order.displayPackageType)
                            DetailRowClient(icon: "scalemass", label: "Салмағы", value: "\(String(format: "%.1f", order.weight)) кг")
                            DetailRowClient(icon: "doc.text", label: "Сипаттама", value: order.packageDescription)
                            DetailRowClient(icon: "dollarsign.circle", label: "Тариф", value: order.displayTariffType)
                            DetailRowClient(icon: "tenge.circle", label: "Құны", value: order.price.formattedTenge(currency: order.currency))
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    .background(Color(.secondarySystemGroupedBackground))
                    .cornerRadius(16)

                    // Dates
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Мерзімдер")
                            .font(.headline)

                        VStack(alignment: .leading, spacing: 8) {
                            DetailRowClient(icon: "calendar", label: "Жасалды", value: order.createdAt.formattedFullDateTime())
                            DetailRowClient(icon: "clock", label: "Болжамды жеткізу", value: order.estimatedDelivery.formattedFullDateTime())

                            if let deliveredAt = order.deliveredAt {
                                DetailRowClient(icon: "checkmark.circle", label: "Жеткізілді", value: deliveredAt.formattedFullDateTime())
                            }
                            if let cancelledAt = order.cancelledAt {
                                DetailRowClient(icon: "xmark.circle", label: "Болдырылмады", value: cancelledAt.formattedFullDateTime())
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    .background(Color(.secondarySystemGroupedBackground))
                    .cornerRadius(16)

                    // Actions
                    if order.orderStatus == .accepted && order.driverId == nil {
                        Button(role: .destructive) {
                            showCancelConfirmation = true
                        } label: {
                            if isCancelling {
                                ProgressView()
                                    .frame(maxWidth: .infinity)
                            } else {
                                Label("Тапсырысты болдырмау", systemImage: "xmark.circle")
                                    .frame(maxWidth: .infinity)
                            }
                        }
                        .padding()
                        .background(Color.red.opacity(0.12))
                        .cornerRadius(12)
                        .disabled(isCancelling)
                    }

                    if order.orderStatus == .delivered && order.driverId != nil && !reviewSubmitted {
                        Button {
                            showReviewSheet = true
                        } label: {
                            Label("Жеткізушіні бағалау", systemImage: "star.fill")
                                .frame(maxWidth: .infinity)
                                .padding()
                                .background(LogisticsTint.primary)
                                .foregroundColor(.white)
                                .cornerRadius(12)
                        }
                    }
                }
                .padding()
            }
            .background(LogisticsTint.canvas(in: colorScheme).ignoresSafeArea())
            .navigationTitle("Тапсырыс мәліметтері")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Жабу") { dismiss() }
                }
            }
            .confirmationDialog("Тапсырысты болдырмау", isPresented: $showCancelConfirmation, titleVisibility: .visible) {
                Button("Тапсырысты болдырмау", role: .destructive) {
                    Task { await cancelOrder() }
                }
                Button("Жоқ", role: .cancel) { }
            } message: {
                Text("Тапсырысты болдырмағыңыз келе ме?")
            }
            .sheet(isPresented: $showReviewSheet) {
                DriverReviewSheet(order: order, orderService: orderService) {
                    reviewSubmitted = true
                }
                .environmentObject(authService)
            }
            .alert("Қате", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    private func cancelOrder() async {
        isCancelling = true
        defer { isCancelling = false }
        do {
            try await orderService.cancelOrder(orderId: order.id)
            dismiss()
        } catch {
            errorMessage = "Тапсырысты болдырмау сәтсіз: \(error.localizedDescription)"
        }
    }
}

private struct DriverReviewSheet: View {
    let order: Order
    @ObservedObject var orderService: OrderService
    let onSubmitted: () -> Void

    @EnvironmentObject var authService: AuthService
    @Environment(\.dismiss) private var dismiss

    @State private var rating = 5
    @State private var comment = ""
    @State private var isSubmitting = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("Бағалау") {
                    HStack(spacing: 12) {
                        ForEach(1...5, id: \.self) { star in
                            Button {
                                rating = star
                            } label: {
                                Image(systemName: star <= rating ? "star.fill" : "star")
                                    .font(.title2)
                                    .foregroundColor(.orange)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 6)
                }

                Section("Пікір (міндетті емес)") {
                    TextField("Жеткізу сапасы туралы пікіріңіз", text: $comment, axis: .vertical)
                        .lineLimit(3...6)
                }

                Section {
                    Button {
                        Task { await submit() }
                    } label: {
                        if isSubmitting {
                            ProgressView()
                                .frame(maxWidth: .infinity)
                        } else {
                            Text("Жіберу")
                                .frame(maxWidth: .infinity)
                                .fontWeight(.semibold)
                        }
                    }
                    .disabled(isSubmitting)
                }
            }
            .navigationTitle("Жеткізушіні бағалау")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Жабу") { dismiss() }
                }
            }
            .alert("Қате", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    private func submit() async {
        guard let user = authService.currentUser else { return }
        isSubmitting = true
        defer { isSubmitting = false }

        do {
            try await orderService.submitReview(
                order: order,
                clientId: user.id,
                clientName: user.name,
                rating: rating,
                comment: comment
            )
            onSubmitted()
            dismiss()
        } catch {
            errorMessage = "Пікір жіберу сәтсіз: \(error.localizedDescription)"
        }
    }
}

struct DetailRowClient: View {
    let icon: String
    let label: String
    let value: String
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .foregroundColor(LogisticsTint.control(in: colorScheme))
                .frame(width: 24)
            Text(LocalizedStringKey(label))
                .foregroundColor(.secondary)
                .font(.subheadline)
            Spacer()
            Text(value)
                .font(.subheadline)
                .fontWeight(.medium)
                .multilineTextAlignment(.trailing)
        }
    }
}

struct OrderProgressView: View {
    let status: String

    private let steps: [(OrderStatus, String, String)] = [
        (.accepted, "Қабылданды", "checkmark.circle"),
        (.inTransit, "Жеткізілуде", "shippingbox"),
        (.atCustoms, "Кеденде", "building.2"),
        (.delivered, "Жеткізілді", "checkmark.seal")
    ]

    private var currentStepIndex: Int {
        steps.firstIndex(where: { $0.0.rawValue == status }) ?? 0
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(0..<steps.count, id: \.self) { index in
                let step = steps[index]
                let isCompleted = index <= currentStepIndex
                let isCurrent = index == currentStepIndex

                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(isCompleted ? LogisticsTint.primary : Color.gray.opacity(0.3))
                            .frame(width: 36, height: 36)

                        Image(systemName: step.2)
                            .foregroundColor(.white)
                            .font(.system(size: 16))
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(LocalizedStringKey(step.1))
                            .font(.subheadline)
                            .fontWeight(isCurrent ? .semibold : .regular)
                            .foregroundColor(isCompleted ? .primary : .secondary)

                        if isCurrent {
                            Text("Ағымдағы статус")
                                .font(.caption)
                                .foregroundColor(LogisticsTint.primary)
                        }
                    }

                    Spacer()

                    if isCompleted {
                        Image(systemName: "checkmark")
                            .foregroundColor(LogisticsTint.primary)
                            .font(.headline)
                    }
                }

                if index < steps.count - 1 {
                    Rectangle()
                        .fill(isCompleted ? LogisticsTint.primary : Color.gray.opacity(0.3))
                        .frame(width: 2, height: 16)
                        .padding(.leading, 17)
                }
            }
        }
    }
}
