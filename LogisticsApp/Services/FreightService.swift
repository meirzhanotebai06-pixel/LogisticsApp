import Foundation
import Combine
import Supabase
import OSLog

struct FreightDraft: Codable {
    var title = ""
    var from_city = "Алматы"
    var to_city = "Астана"
    var vehicle_class = FreightClass.light
    var body = FreightBody.curtain
    var loading = FreightLoading.rear
    var items = [CargoPlace()]
    var pickup_address = ""
    var delivery_address = ""
    var contact = ""
    var instructions = ""
    var pickup_at = Date().addingTimeInterval(7 * 86400 + 3600)
    var delivery_by = Date().addingTimeInterval(8 * 86400)
    var bid_deadline = Date().addingTimeInterval(7 * 86400)
    var weight: Double { items.reduce(0) { $0 + $1.totalWeight } }

    mutating func refreshDefaultSchedule(from reference: Date = Date()) {
        bid_deadline = reference.addingTimeInterval(7 * 86400)
        pickup_at = reference.addingTimeInterval(7 * 86400 + 3600)
        delivery_by = reference.addingTimeInterval(8 * 86400)
    }

    var titleValid: Bool { (3...160).contains(title.trimmingCharacters(in: .whitespacesAndNewlines).count) }

    var valid: Bool {
        titleValid
        && from_city != to_city && FreightCities.names.contains(from_city) && FreightCities.names.contains(to_city)
        && (1...20).contains(items.count) && items.allSatisfy(\.valid) && weight <= Double(vehicle_class.rawValue)
        && (5...500).contains(pickup_address.trimmingCharacters(in: .whitespacesAndNewlines).count)
        && (5...500).contains(delivery_address.trimmingCharacters(in: .whitespacesAndNewlines).count)
        && (5...200).contains(contact.trimmingCharacters(in: .whitespacesAndNewlines).count) && instructions.count <= 2000
    }
}

enum FreightCities {
    static let names = ["Алматы", "Астана", "Шымкент", "Караганда", "Актобе", "Атырау", "Актау", "Павлодар", "Костанай", "Семей", "Усть-Каменогорск", "Тараз", "Кызылорда", "Петропавловск", "Кокшетау", "Талдыкорган", "Уральск"]
}

@MainActor
final class FreightService: ObservableObject {
    @Published var requests: [FreightRequest] = []
    @Published var busy = false
    @Published var error: String?
    @Published var hasMore = false
    private let client = SupabaseManager.client
    private let logger = Logger(subsystem: "com.meirzhan.LogisticsApp", category: "freight")
    private var page = 0
    private let pageSize = 40
    private var reloadRequested = false
    private var realtimeChannel: RealtimeChannelV2?
    private var realtimeTask: Task<Void, Never>?

    func startRealtime() {
        guard realtimeChannel == nil else { return }
        let channel = client.channel("freight-\(UUID().uuidString)")
        let changes = channel.postgresChange(AnyAction.self, schema: "public", table: "freight_requests")
        realtimeChannel = channel

        realtimeTask = Task { [weak self] in
            await channel.subscribe()
            for await _ in changes {
                if Task.isCancelled || self == nil { return }
                await self?.load(reset: true)
            }
        }
    }

    func stopRealtime() {
        realtimeTask?.cancel()
        realtimeTask = nil
        if let channel = realtimeChannel {
            realtimeChannel = nil
            Task {
                await client.removeChannel(channel)
            }
        }
    }

    func load(reset: Bool = true) async {
        guard !busy else {
            if reset { reloadRequested = true }
            return
        }
        busy = true
        defer {
            busy = false
            if reloadRequested {
                reloadRequested = false
                Task { await load() }
            }
        }
        do {
            let next = reset ? 0 : page + 1
            let rows: [FreightRequest] = try await client.from("freight_requests").select()
                .order("created_at", ascending: false).order("id", ascending: false)
                .range(from: next * pageSize, to: next * pageSize + pageSize - 1).execute().value
            requests = reset ? rows : requests + rows.filter { row in !requests.contains { $0.id == row.id } }
            page = next
            hasMore = rows.count == pageSize
            error = nil
        } catch { report(error, action: "load_requests") }
    }

    func request(_ id: String) async throws -> FreightRequest {
        try await client.from("freight_requests").select().eq("id", value: id).single().execute().value
    }

    func findRequest(_ id: UUID, ownerID: String? = nil) async throws -> FreightRequest? {
        let query = client.from("freight_requests").select().eq("id", value: id.uuidString.lowercased())
        let filtered = ownerID.map { query.eq("client_id", value: $0.lowercased()) } ?? query
        let rows: [FreightRequest] = try await filtered.limit(1).execute().value
        return rows.first
    }

    func findRequestByTrackNumber(_ rawQuery: String) async -> FreightRequest? {
        let normalized = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !normalized.isEmpty else { return nil }

        if let local = requests.first(where: { $0.displayTrackNumber == normalized }) {
            return local
        }

        do {
            let rows: [FreightRequest] = try await client
                .from("freight_requests")
                .select()
                .ilike("track_number", pattern: normalized)
                .limit(1)
                .execute()
                .value
            if let match = rows.first {
                return match
            }
        } catch {
            logger.info("Track number column lookup fallback: \(error.localizedDescription, privacy: .public)")
        }

        do {
            let fallbackRows: [FreightRequest] = try await client
                .from("freight_requests")
                .select()
                .order("created_at", ascending: false)
                .limit(200)
                .execute()
                .value
            return fallbackRows.first { $0.displayTrackNumber == normalized }
        } catch {
            return nil
        }
    }

    func bids(_ id: String) async throws -> [FreightBid] {
        try await client.from("freight_bids").select().eq("request_id", value: id)
            .order("created_at").limit(200).execute().value
    }
    func selectedBid(_ id: String) async throws -> FreightBid {
        try await client.from("freight_bids").select().eq("id", value: id).single().execute().value
    }
    func events(_ id: String) async throws -> [FreightEvent] {
        try await client.from("freight_events").select().eq("request_id", value: id)
            .order("created_at", ascending: false).order("id").limit(100).execute().value
    }
    func details(_ id: String) async throws -> FreightPrivateDetails {
        try await client.from("freight_private_details").select("request_id,pickup_address,delivery_address,contact,instructions")
            .eq("request_id", value: id).single().execute().value
    }
    func vehicle(_ userID: String) async throws -> FreightVehicle? {
        let rows: [FreightVehicle] = try await client.rpc("my_verified_truck").execute().value
        return rows.first
    }
    func reviews(_ id: String) async throws -> [FreightReview] {
        try await client.from("freight_reviews").select().eq("request_id", value: id).limit(1).execute().value
    }

    func publish(id: UUID, draft: FreightDraft) async throws {
        struct Params: Encodable { let p_id: UUID; let p_payload: FreightDraft }
        try await call("freight_publish", Params(p_id: id, p_payload: draft), trace: id.uuidString)
    }
    func publishTruck(_ vehicle: FreightVehicle, source: String, documents: [String: String]) async throws {
        struct Params: Encodable { let p_vehicle: FreightVehicle; let p_source: String; let p_documents: [String: String] }
        try await call("publish_verified_truck", Params(p_vehicle: vehicle, p_source: source, p_documents: documents))
    }
    func bid(id: UUID, request: String, amount: Int, terms: String, until: Date, layout: Bool) async throws {
        struct Params: Encodable {
            let p_id: UUID; let p_request: String; let p_amount: Int; let p_terms: String; let p_valid_until: Date; let p_layout_confirmed: Bool
        }
        try await call("freight_submit_bid", Params(p_id: id, p_request: request, p_amount: amount, p_terms: terms, p_valid_until: until, p_layout_confirmed: layout))
    }
    func withdraw(_ id: String) async throws {
        struct Params: Encodable { let p_bid: String }
        try await call("freight_withdraw_bid", Params(p_bid: id))
    }
    func choose(request: FreightRequest, bid: FreightBid) async throws {
        struct Params: Encodable { let p_request: String; let p_bid: String; let p_version: Int }
        try await call("freight_choose_bid", Params(p_request: request.id, p_bid: bid.id, p_version: request.version))
    }
    func confirm(_ id: String) async throws {
        struct Params: Encodable { let p_request: String }
        try await call("freight_confirm", Params(p_request: id))
    }
    func transition(operation: UUID, request: FreightRequest, target: FreightPhase, note: String, evidence: String?) async throws {
        struct Params: Encodable {
            let p_operation: UUID; let p_request: String; let p_expected: String; let p_target: String; let p_note: String; let p_evidence: String?
        }
        try await call("freight_transition", Params(p_operation: operation, p_request: request.id, p_expected: request.status.rawValue,
            p_target: target.rawValue, p_note: note, p_evidence: evidence), trace: operation.uuidString)
    }
    func review(_ request: String, rating: Int, comment: String) async throws {
        struct Params: Encodable { let p_request: String; let p_rating: Int; let p_comment: String }
        try await call("freight_review", Params(p_request: request, p_rating: rating, p_comment: comment))
    }
    func uploadEvidence(request: String, userID: String, data: Data, mime: String) async throws -> String {
        guard !data.isEmpty, data.count <= 10485760, ["application/pdf", "image/jpeg", "image/png"].contains(mime) else {
            throw FreightFailure.invalidFile
        }
        let signatureMatches = (mime == "application/pdf" && data.starts(with: Array("%PDF-".utf8)))
            || (mime == "image/jpeg" && data.starts(with: [0xff, 0xd8, 0xff]))
            || (mime == "image/png" && data.starts(with: [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]))
        guard signatureMatches else { throw FreightFailure.invalidFile }
        let ext = mime == "application/pdf" ? "pdf" : (mime == "image/png" ? "png" : "jpg")
        let path = "\(request.lowercased())/\(userID.lowercased())/\(UUID().uuidString.lowercased()).\(ext)"
        _ = try await client.storage.from("freight-evidence").upload(path, data: data, options: FileOptions(contentType: mime, upsert: false))
        return path
    }
    func evidenceURL(_ path: String) async throws -> URL {
        try await client.storage.from("freight-evidence").createSignedURL(path: path, expiresIn: 300)
    }
    private func call<P: Encodable>(_ name: String, _ params: P, trace: String = UUID().uuidString) async throws {
        logger.info("RPC start: \(name, privacy: .public) trace=\(trace, privacy: .public)")
        let started = Date()
        do {
            _ = try await client.rpc(name, params: params).execute()
            ServiceMonitor.shared.record(operation: name, succeeded: true, since: started)
            logger.info("RPC success: \(name, privacy: .public) trace=\(trace, privacy: .public)")
        } catch {
            logger.error("RPC failed: \(name, privacy: .public) trace=\(trace, privacy: .public)")
            // Отказ по бизнес-правилу — сервер ответил корректно и не расходует error budget.
            ServiceMonitor.shared.record(operation: name, succeeded: isDefiniteRejection(error), since: started)
            throw error
        }
    }
    func report(_ failure: Error, action: String) {
        logger.error("Operation failed: \(action, privacy: .public)")
        if let pg = failure as? PostgrestError {
            switch pg.code ?? "" {
            case "42P01", "PGRST202", "PGRST205", "42883": error = InterfaceText.value("Грузовой модуль ещё не настроен на сервере. Обратитесь к администратору.")
            case "P0001": error = InterfaceText.value(pg.message)
            case "42501": error = InterfaceText.value("Недостаточно прав для этого действия. Обновите данные или обратитесь к администратору.")
            case "PGRST116": error = InterfaceText.value("Заявка недоступна или уже изменилась. Обновите список.")
            case "23505": error = InterfaceText.value("Такая операция уже существует. Обновите заявку перед повтором.")
            case "23514", "23502", "22003", "22P02": error = InterfaceText.value("Проверьте обязательные поля, сроки, вес и габариты. Данные не сохранены.")
            default: error = InterfaceText.value("Сервер не подтвердил действие. Обновите заявку перед повтором.")
            }
        } else {
            error = (failure as? FreightFailure)?.errorDescription ?? "Не удалось подтвердить результат. Проверьте связь и обновите данные перед повтором."
        }
    }
    func isDefiniteRejection(_ failure: Error) -> Bool {
        guard let pg = failure as? PostgrestError else { return false }
        return ["P0001", "23514", "23502", "22003", "22P02"].contains(pg.code ?? "")
    }

    deinit {
        realtimeTask?.cancel()
    }
}

enum FreightFailure: LocalizedError {
    case invalidFile
    var errorDescription: String? { "Выберите PDF, JPEG или PNG размером от 1 байта до 10 МБ." }
}
