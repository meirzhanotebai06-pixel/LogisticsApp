import SwiftUI
import MapKit
import Supabase

private struct ConfirmedRouteItem: Identifiable {
    let id: String
    let trackNumber: String
    let title: String
    let fromName: String
    let toName: String
    let statusTitle: String
    let fromCoordinate: CLLocationCoordinate2D
    let toCoordinate: CLLocationCoordinate2D
    let color: Color
    let pairSiblingIndex: Int
    let freightRequest: FreightRequest?
}

struct MapView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @EnvironmentObject private var authService: AuthService

    @State private var routes: [ConfirmedRouteItem] = []
    @State private var polylines: [String: [CLLocationCoordinate2D]] = [:]
    @State private var selectedRouteID: String?
    @State private var detailRequest: FreightRequest?
    @State private var isLoading = true
    @State private var cameraPosition: MapCameraPosition = .region(
        MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 48.0, longitude: 67.0),
            span: MKCoordinateSpan(latitudeDelta: 14.0, longitudeDelta: 22.0)
        )
    )

    private static let routePalette: [Color] = [
        Color(red: 0.04, green: 0.48, blue: 0.49), // Teal
        Color(red: 0.92, green: 0.36, blue: 0.06), // Deep Orange
        Color(red: 0.15, green: 0.39, blue: 0.92), // Royal Blue
        Color(red: 0.58, green: 0.20, blue: 0.92), // Violet
        Color(red: 0.86, green: 0.15, blue: 0.24), // Crimson
        Color(red: 0.05, green: 0.63, blue: 0.38), // Emerald
        Color(red: 0.82, green: 0.53, blue: 0.02), // Amber
        Color(red: 0.84, green: 0.16, blue: 0.52)  // Magenta
    ]

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                Map(position: $cameraPosition) {
                    ForEach(routes) { item in
                        let isSelected = selectedRouteID == nil || selectedRouteID == item.id
                        let coords = polylines[item.id] ?? fallbackArc(for: item)

                        MapPolyline(coordinates: coords)
                            .stroke(
                                item.color.opacity(isSelected ? 0.95 : 0.38),
                                style: StrokeStyle(
                                    lineWidth: selectedRouteID == item.id ? 6 : 4,
                                    lineCap: .round,
                                    lineJoin: .round
                                )
                            )

                        Annotation(item.fromName, coordinate: item.fromCoordinate) {
                            Circle()
                                .fill(item.color)
                                .frame(width: 14, height: 14)
                                .overlay {
                                    Circle().strokeBorder(.white, lineWidth: 2.5)
                                }
                                .shadow(radius: 2)
                        }

                        Annotation("\(item.trackNumber) · \(item.toName)", coordinate: item.toCoordinate) {
                            Image(systemName: "mappin.circle.fill")
                                .font(.title3)
                                .foregroundStyle(item.color)
                                .background(Circle().fill(.white).padding(2))
                                .shadow(radius: 2)
                        }
                    }
                }
                .ignoresSafeArea(edges: .bottom)

                VStack {
                    topFloatingHeader
                    Spacer()
                    bottomRoutesCard
                }
            }
            .navigationTitle("Карта")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Закрыть") { dismiss() }
                }
            }
            .navigationDestination(item: $detailRequest) { req in
                FreightDetailView(request: req)
            }
            .task {
                await loadConfirmedRoutes()
            }
        }
    }

    // MARK: - Top Floating Header

    private var topFloatingHeader: some View {
        HStack(spacing: 10) {
            Image(systemName: "point.topleft.down.curvedto.point.bottomright.up")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(LogisticsTint.control(in: colorScheme))

            Text("Подтверждённые маршруты: \(routes.count)")
                .font(.subheadline.weight(.bold))

            Spacer()

            if routes.count > 1 {
                Button {
                    withAnimation {
                        selectedRouteID = nil
                        fitAllRoutes()
                    }
                } label: {
                    Text("Барлық маршрут")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(LogisticsTint.control(in: colorScheme))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(LogisticsTint.primary.opacity(0.12), in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(LogisticsTint.cardBorder(in: colorScheme), lineWidth: 1)
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
    }

    // MARK: - Bottom Legend Card

    @ViewBuilder
    private var bottomRoutesCard: some View {
        if isLoading {
            HStack(spacing: 10) {
                ProgressView()
                Text("Жүктелуде...")
                    .font(.subheadline.weight(.medium))
            }
            .padding(16)
            .frame(maxWidth: .infinity)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .padding(16)
        } else if routes.isEmpty {
            VStack(spacing: 6) {
                Image(systemName: "map")
                    .font(.title2)
                    .foregroundStyle(LogisticsTint.control(in: colorScheme))
                Text("Подтверждённых заказов пока нет")
                    .font(.subheadline.weight(.bold))
                Text("Когда перевозчик подтвердит заказ, маршрут появится на карте со своим цветом.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(18)
            .frame(maxWidth: .infinity)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(LogisticsTint.cardBorder(in: colorScheme), lineWidth: 1)
            }
            .padding(16)
        } else {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(routes) { item in
                        routeLegendCard(item)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 6)
            }
            .padding(.bottom, 12)
        }
    }

    private func routeLegendCard(_ item: ConfirmedRouteItem) -> some View {
        let isFocused = selectedRouteID == item.id
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                // Route line color identifier
                Capsule()
                    .fill(item.color)
                    .frame(width: 26, height: 6)

                Text(verbatim: item.trackNumber)
                    .font(.caption.weight(.bold).monospaced())
                    .foregroundStyle(.primary)

                Spacer(minLength: 6)

                Text(item.statusTitle)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(item.color)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(item.color.opacity(0.14), in: Capsule())
            }

            HStack(spacing: 5) {
                Text(item.fromName)
                    .font(.subheadline.weight(.bold))
                Image(systemName: "arrow.right")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(item.color)
                Text(item.toName)
                    .font(.subheadline.weight(.bold))
            }
            .lineLimit(1)

            HStack {
                Text(item.title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                Spacer(minLength: 8)

                if let req = item.freightRequest {
                    Button {
                        detailRequest = req
                    } label: {
                        Image(systemName: "arrow.up.right.circle.fill")
                            .font(.body)
                            .foregroundStyle(item.color)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("Мәліметтерді көру"))
                }
            }
        }
        .padding(14)
        .frame(width: 265, alignment: .leading)
        .background(
            LogisticsTint.card(in: colorScheme),
            in: RoundedRectangle(cornerRadius: 20, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(isFocused ? item.color : LogisticsTint.cardBorder(in: colorScheme), lineWidth: isFocused ? 2 : 1)
        }
        .shadow(color: .black.opacity(colorScheme == .dark ? 0.25 : 0.08), radius: 10, x: 0, y: 4)
        .onTapGesture {
            withAnimation(.snappy(duration: 0.25)) {
                if selectedRouteID == item.id {
                    selectedRouteID = nil
                    fitAllRoutes()
                } else {
                    selectedRouteID = item.id
                    focus(on: item)
                }
            }
        }
    }

    // MARK: - Data & Route Geometry

    private func loadConfirmedRoutes() async {
        isLoading = true
        defer { isLoading = false }

        let userID = authService.currentUser?.id.lowercased() ?? ""
        let userRole = authService.currentUser?.userType ?? .client
        var built: [ConfirmedRouteItem] = []
        var pairCounts: [String: Int] = [:]

        // 1. Confirmed freight requests
        if let freightRows: [FreightRequest] = try? await SupabaseManager.client
            .from("freight_requests")
            .select()
            .order("created_at", ascending: false)
            .limit(200)
            .execute()
            .value {

            let confirmedFreight = freightRows.filter { req in
                let isConfirmed = (req.confirmed_at != nil || req.status.isConfirmedForMap || req.status == .closed)
                    && req.status != .cancelled
                    && req.status != .published
                    && req.status != .awaitingConfirmation
                guard isConfirmed else { return false }
                if userRole == .admin { return true }
                return req.client_id.lowercased() == userID || req.carrier_id?.lowercased() == userID
            }

            for req in confirmedFreight {
                guard let fromCoord = CitiesDatabase.getCoordinate(cityName: req.from_city),
                      let toCoord = CitiesDatabase.getCoordinate(cityName: req.to_city) else { continue }
                let pairKey = [req.from_city.lowercased(), req.to_city.lowercased()].sorted().joined(separator: "|")
                let siblingIndex = pairCounts[pairKey, default: 0]
                pairCounts[pairKey] = siblingIndex + 1

                let color = Self.routePalette[built.count % Self.routePalette.count]
                built.append(
                    ConfirmedRouteItem(
                        id: "freight-\(req.id)",
                        trackNumber: req.displayTrackNumber,
                        title: req.title,
                        fromName: InterfaceText.value(req.from_city),
                        toName: InterfaceText.value(req.to_city),
                        statusTitle: req.status.title,
                        fromCoordinate: fromCoord,
                        toCoordinate: toCoord,
                        color: color,
                        pairSiblingIndex: siblingIndex,
                        freightRequest: req
                    )
                )
            }
        }

        // 2. Confirmed legacy orders (with assigned driver and non-cancelled)
        if let legacyRows: [OrderRow] = try? await SupabaseManager.client
            .from("orders")
            .select()
            .order("created_at", ascending: false)
            .limit(100)
            .execute()
            .value {

            let confirmedLegacy = legacyRows.map { $0.toOrder() }.filter { order in
                let isConfirmed = order.driverId != nil && order.orderStatus != .cancelled
                guard isConfirmed else { return false }
                if userRole == .admin { return true }
                return order.clientId.lowercased() == userID || order.driverId?.lowercased() == userID
            }

            for order in confirmedLegacy {
                guard let fromCoord = CitiesDatabase.getCoordinate(cityName: order.fromAddress),
                      let toCoord = CitiesDatabase.getCoordinate(cityName: order.toAddress) else { continue }
                let pairKey = [order.fromAddress.lowercased(), order.toAddress.lowercased()].sorted().joined(separator: "|")
                let siblingIndex = pairCounts[pairKey, default: 0]
                pairCounts[pairKey] = siblingIndex + 1

                let color = Self.routePalette[built.count % Self.routePalette.count]
                built.append(
                    ConfirmedRouteItem(
                        id: "legacy-\(order.id)",
                        trackNumber: order.trackNumber,
                        title: order.packageDescription,
                        fromName: order.fromAddress,
                        toName: order.toAddress,
                        statusTitle: order.orderStatus.title,
                        fromCoordinate: fromCoord,
                        toCoordinate: toCoord,
                        color: color,
                        pairSiblingIndex: siblingIndex,
                        freightRequest: nil
                    )
                )
            }
        }

        routes = built
        fitAllRoutes()

        // Request road directions for single-route pairs; keep distinct curved arcs when multiple orders share identical cities
        for item in built where item.pairSiblingIndex == 0 {
            Task {
                if let roadCoords = await fetchAutomobileRoute(from: item.fromCoordinate, to: item.toCoordinate) {
                    polylines[item.id] = roadCoords
                }
            }
        }
    }

    private func fetchAutomobileRoute(
        from start: CLLocationCoordinate2D,
        to end: CLLocationCoordinate2D
    ) async -> [CLLocationCoordinate2D]? {
        let request = MKDirections.Request()
        request.source = MKMapItem(placemark: MKPlacemark(coordinate: start))
        request.destination = MKMapItem(placemark: MKPlacemark(coordinate: end))
        request.transportType = .automobile

        do {
            let response = try await MKDirections(request: request).calculate()
            guard let polyline = response.routes.first?.polyline, polyline.pointCount > 1 else { return nil }
            var coords = Array(repeating: CLLocationCoordinate2D(), count: polyline.pointCount)
            polyline.getCoordinates(&coords, range: NSRange(location: 0, length: polyline.pointCount))
            return coords
        } catch {
            return nil
        }
    }

    private func fallbackArc(for item: ConfirmedRouteItem) -> [CLLocationCoordinate2D] {
        let a = item.fromCoordinate
        let b = item.toCoordinate
        let dx = b.longitude - a.longitude
        let dy = b.latitude - a.latitude
        let length = max(hypot(dx, dy), 0.001)
        let normalLat = -dx / length
        let normalLon = dy / length

        let direction: Double = item.pairSiblingIndex.isMultiple(of: 2) ? 1.0 : -1.0
        let tier = Double((item.pairSiblingIndex + 1) / 2)
        let curvature = (0.04 + tier * 0.055) * direction * length

        let steps = 24
        return (0...steps).map { step in
            let t = Double(step) / Double(steps)
            let bend = 4.0 * t * (1.0 - t) * curvature
            return CLLocationCoordinate2D(
                latitude: a.latitude + dy * t + normalLat * bend,
                longitude: a.longitude + dx * t + normalLon * bend
            )
        }
    }

    private func focus(on item: ConfirmedRouteItem) {
        let centerLat = (item.fromCoordinate.latitude + item.toCoordinate.latitude) / 2
        let centerLon = (item.fromCoordinate.longitude + item.toCoordinate.longitude) / 2
        let latSpan = max(abs(item.fromCoordinate.latitude - item.toCoordinate.latitude) * 1.6, 1.8)
        let lonSpan = max(abs(item.fromCoordinate.longitude - item.toCoordinate.longitude) * 1.6, 2.2)

        cameraPosition = .region(
            MKCoordinateRegion(
                center: CLLocationCoordinate2D(latitude: centerLat, longitude: centerLon),
                span: MKCoordinateSpan(latitudeDelta: latSpan, longitudeDelta: lonSpan)
            )
        )
    }

    private func fitAllRoutes() {
        guard !routes.isEmpty else { return }
        let coords = routes.flatMap { [$0.fromCoordinate, $0.toCoordinate] }
        guard let minLat = coords.map(\.latitude).min(),
              let maxLat = coords.map(\.latitude).max(),
              let minLon = coords.map(\.longitude).min(),
              let maxLon = coords.map(\.longitude).max() else { return }

        let center = CLLocationCoordinate2D(
            latitude: (minLat + maxLat) / 2,
            longitude: (minLon + maxLon) / 2
        )
        let span = MKCoordinateSpan(
            latitudeDelta: max((maxLat - minLat) * 1.55, 2.5),
            longitudeDelta: max((maxLon - minLon) * 1.55, 3.5)
        )
        cameraPosition = .region(MKCoordinateRegion(center: center, span: span))
    }
}
