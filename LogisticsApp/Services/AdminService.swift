import Foundation
import Combine
import Supabase

enum DocumentVerificationStatus: String {
    case pending
    case approved
    case rejected
}

@MainActor
final class AdminService: ObservableObject {
    @Published var drivers: [AppUser] = []
    @Published var allFreightRequests: [FreightRequest] = []
    @Published var allOrders: [Order] = []
    @Published var profileNamesByID: [String: String] = [:]
    @Published var freightVehiclesByDriver: [String: FreightVehicle] = [:]
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var updatingDocumentKey: String?
    @Published var updatingOrderId: String?

    private let client = SupabaseManager.client
    private var realtimeChannel: RealtimeChannelV2?
    private var realtimeTask: Task<Void, Never>?

    func startListening() {
        stopListening()
        isLoading = true

        Task {
            await reloadAll()
            isLoading = false
        }

        let channel = client.channel("admin-\(UUID().uuidString)")
        let freightChanges = channel.postgresChange(AnyAction.self, schema: "public", table: "freight_requests")
        let orderChanges = channel.postgresChange(AnyAction.self, schema: "public", table: "orders")
        let docChanges = channel.postgresChange(AnyAction.self, schema: "public", table: "driver_documents")
        let truckChanges = channel.postgresChange(AnyAction.self, schema: "public", table: "freight_vehicles")
        self.realtimeChannel = channel

        realtimeTask = Task { [weak self] in
            await channel.subscribe()
            await withTaskGroup(of: Void.self) { group in
                group.addTask { [weak self] in
                    for await _ in freightChanges {
                        if Task.isCancelled { return }
                        await self?.reloadOrders()
                    }
                }
                group.addTask { [weak self] in
                    for await _ in orderChanges {
                        if Task.isCancelled { return }
                        await self?.reloadOrders()
                    }
                }
                group.addTask { [weak self] in
                    for await _ in docChanges {
                        if Task.isCancelled { return }
                        await self?.reloadDrivers()
                    }
                }
                group.addTask { [weak self] in
                    for await _ in truckChanges {
                        if Task.isCancelled { return }
                        await self?.reloadDrivers()
                    }
                }
            }
        }
    }

    func stopListening() {
        realtimeTask?.cancel()
        realtimeTask = nil
        if let channel = realtimeChannel {
            realtimeChannel = nil
            Task {
                await client.removeChannel(channel)
            }
        }
    }

    func reloadAll() async {
        await reloadDrivers()
        await reloadOrders()
    }

    func reloadDrivers() async {
        do {
            let profiles: [ProfileRow] = try await client
                .from("profiles")
                .select()
                .order("name", ascending: true)
                .execute()
                .value

            self.profileNamesByID = Dictionary(
                uniqueKeysWithValues: profiles.map { ($0.id.lowercased(), $0.name) }
            )

            let driverProfiles = profiles.filter { $0.userType == UserType.driver.rawValue }

            let vehicles: [VehicleRow] = try await client
                .from("vehicles")
                .select()
                .execute()
                .value

            let docRows: [DriverDocumentRow] = try await client
                .from("driver_documents")
                .select()
                .execute()
                .value

            if let freightTrucks: [FreightVehicle] = try? await client
                .from("freight_vehicles")
                .select()
                .execute()
                .value {
                self.freightVehiclesByDriver = Dictionary(
                    uniqueKeysWithValues: freightTrucks.map { ($0.carrier_id.lowercased(), $0) }
                )
            }

            let vehicleByDriver = Dictionary(uniqueKeysWithValues: vehicles.map { ($0.driverId.lowercased(), $0) })
            let docsByDriver = Dictionary(grouping: docRows) { $0.driverId.lowercased() }

            self.drivers = driverProfiles.compactMap { profile in
                let key = profile.id.lowercased()
                let docs = VehicleDocuments.from(rows: docsByDriver[key] ?? [])
                let vehicleInfo: VehicleInfo?
                if let vehicle = vehicleByDriver[key] {
                    vehicleInfo = VehicleInfo(
                        model: vehicle.model,
                        plateNumber: vehicle.plateNumber,
                        capacity: vehicle.capacity,
                        documents: docs
                    )
                } else {
                    vehicleInfo = nil
                }
                return profile.toAppUser(vehicleInfo: vehicleInfo)
            }
        } catch {
            errorMessage = "Жүргізушілерді жүктеу сәтсіз: \(error.localizedDescription)"
        }
    }

    func reloadOrders() async {
        // 1. Load all freight_requests created for all time by all clients
        do {
            var collected: [FreightRequest] = []
            let batchSize = 500
            var offset = 0
            while true {
                let batch: [FreightRequest] = try await client
                    .from("freight_requests")
                    .select()
                    .order("created_at", ascending: false)
                    .range(from: offset, to: offset + batchSize - 1)
                    .execute()
                    .value
                collected.append(contentsOf: batch)
                if batch.count < batchSize { break }
                offset += batchSize
            }
            self.allFreightRequests = collected
        } catch {
            // Keep working if freight table is not migrated yet
        }

        // 2. Load historical parcel orders as well
        do {
            let orderRows: [OrderRow] = try await client
                .from("orders")
                .select()
                .order("created_at", ascending: false)
                .execute()
                .value

            let orderIds = orderRows.map(\.id)
            var groupedEvents: [String: [OrderStatusEvent]] = [:]
            if !orderIds.isEmpty {
                let events: [OrderStatusEventRow] = try await client
                    .from("order_status_events")
                    .select()
                    .in("order_id", values: orderIds)
                    .order("created_at", ascending: true)
                    .execute()
                    .value
                for row in events {
                    groupedEvents[row.orderId, default: []].append(row.toEvent())
                }
            }

            self.allOrders = orderRows.map { $0.toOrder(events: groupedEvents[$0.id] ?? []) }
        } catch {
            errorMessage = "Тапсырыстарды жүктеу сәтсіз: \(error.localizedDescription)"
        }
    }

    func reviewDocument(
        driverId: String,
        documentType: DocumentType,
        revision: UUID?,
        status: DocumentVerificationStatus,
        rejectionReason: String? = nil
    ) async {
        let key = "\(driverId)-\(documentType.fieldName)"
        updatingDocumentKey = key
        defer { updatingDocumentKey = nil }

        guard let revision else {
            errorMessage = "Документ изменился. Обновите данные."
            return
        }
        do {
            let params = [
                "p_driver": driverId,
                "p_type": documentType.rawValue,
                "p_revision": revision.uuidString,
                "p_status": status.rawValue,
                "p_reason": rejectionReason ?? ""
            ]
            try await client.rpc("review_driver_document", params: params).execute()
            await reloadDrivers()
        } catch {
            errorMessage = "Құжат статусын өзгерту сәтсіз: \(error.localizedDescription)"
        }
    }

    func cancelOrder(orderId: String) async {
        updatingOrderId = orderId
        defer { updatingOrderId = nil }

        struct AdminCancelPayload: Encodable {
            let status: String
            let cancelledAt: Date
            let updatedAt: Date

            enum CodingKeys: String, CodingKey {
                case status
                case cancelledAt = "cancelled_at"
                case updatedAt = "updated_at"
            }
        }

        let now = Date()
        do {
            try await client
                .from("orders")
                .update(AdminCancelPayload(status: OrderStatus.cancelled.rawValue, cancelledAt: now, updatedAt: now))
                .eq("id", value: orderId)
                .execute()

            let eventRow = OrderStatusEventRow(
                id: UUID().uuidString.lowercased(),
                orderId: orderId,
                status: OrderStatus.cancelled.rawValue,
                note: "Администратор тапсырысты болдырмады",
                createdAt: now
            )
            try await client.from("order_status_events").insert(eventRow).execute()
            await reloadOrders()
        } catch {
            errorMessage = "Тапсырысты болдырмау сәтсіз: \(error.localizedDescription)"
        }
    }

    func unassignDriver(orderId: String) async {
        updatingOrderId = orderId
        defer { updatingOrderId = nil }

        struct UnassignPayload: Encodable {
            let driverId: String? = nil
            let driverName: String? = nil
            let driverPhone: String? = nil
            let driverLatitude: Double? = nil
            let driverLongitude: Double? = nil
            let status: String
            let updatedAt: Date

            enum CodingKeys: String, CodingKey {
                case driverId = "driver_id"
                case driverName = "driver_name"
                case driverPhone = "driver_phone"
                case driverLatitude = "driver_latitude"
                case driverLongitude = "driver_longitude"
                case status
                case updatedAt = "updated_at"
            }

            func encode(to encoder: Encoder) throws {
                var container = encoder.container(keyedBy: CodingKeys.self)
                try container.encodeNil(forKey: .driverId)
                try container.encodeNil(forKey: .driverName)
                try container.encodeNil(forKey: .driverPhone)
                try container.encodeNil(forKey: .driverLatitude)
                try container.encodeNil(forKey: .driverLongitude)
                try container.encode(status, forKey: .status)
                try container.encode(updatedAt, forKey: .updatedAt)
            }
        }

        let now = Date()
        do {
            try await client
                .from("orders")
                .update(UnassignPayload(status: OrderStatus.accepted.rawValue, updatedAt: now))
                .eq("id", value: orderId)
                .execute()

            let eventRow = OrderStatusEventRow(
                id: UUID().uuidString.lowercased(),
                orderId: orderId,
                status: OrderStatus.accepted.rawValue,
                note: "Администратор жүргізушіні босатты",
                createdAt: now
            )
            try await client.from("order_status_events").insert(eventRow).execute()
            await reloadOrders()
        } catch {
            errorMessage = "Жүргізушіні босату сәтсіз: \(error.localizedDescription)"
        }
    }

    deinit {
        realtimeTask?.cancel()
    }
}

extension VehicleDocuments {
    func document(for type: DocumentType) -> DocumentInfo? {
        switch type {
        case .insurance: return insurance
        case .driverLicense: return driverLicense
        case .vehicleRegistration: return vehicleRegistration
        case .technicalInspection: return technicalInspection
        }
    }

    var allDocuments: [DocumentInfo] {
        [insurance, driverLicense, vehicleRegistration, technicalInspection].compactMap { $0 }
    }
}

extension DocumentInfo {
    var effectiveVerificationStatus: DocumentVerificationStatus {
        if let verificationStatus,
           let status = DocumentVerificationStatus(rawValue: verificationStatus) {
            return status
        }
        return isVerified ? .approved : .pending
    }
}
