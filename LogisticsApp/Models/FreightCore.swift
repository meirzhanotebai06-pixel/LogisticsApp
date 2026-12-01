import Foundation

enum InterfaceText {
    static var locale: Locale { Locale(identifier: UserDefaults.standard.string(forKey: "interfaceLanguage") == "ru" ? "ru_KZ" : "kk_KZ") }
    static func value(_ key: String) -> String {
        let language = locale.identifier.hasPrefix("ru") ? "ru" : "kk"
        guard let path = Bundle.main.path(forResource: language, ofType: "lproj"),
              let bundle = Bundle(path: path) else { return key }
        return bundle.localizedString(forKey: key, value: key, table: nil)
    }
}

enum FreightClass: Int, Codable, CaseIterable, Identifiable {
    case light = 1500, small = 3000, medium = 5000, large = 10000
    var id: Int { rawValue }
    var title: String {
        let tonnes = (Double(rawValue) / 1000).formatted(.number.locale(InterfaceText.locale))
        return InterfaceText.locale.identifier.hasPrefix("ru") ? "До \(tonnes) т" : "\(tonnes) т дейін"
    }
    var rate: Int { switch self { case .light: 250; case .small: 350; case .medium: 450; case .large: 550 } }
    var minimum: Int { switch self { case .light: 40000; case .small: 60000; case .medium: 80000; case .large: 120000 } }
    func estimate(roadKm: Double?) -> Int? {
        guard let km = roadKm, km.isFinite, km > 0, km <= 15000 else { return nil }
        return max(minimum, Int((km * Double(rate)).rounded(.up)))
    }
}

enum FreightBody: String, Codable, CaseIterable, Identifiable {
    case curtain, box, flatbed
    var id: String { rawValue }
    var title: String { switch self { case .curtain: InterfaceText.value("Тент"); case .box: InterfaceText.value("Фургон"); case .flatbed: InterfaceText.value("Бортовой") } }
}

enum FreightLoading: String, Codable, CaseIterable, Identifiable {
    case rear, side, top
    var id: String { rawValue }
    var title: String { switch self { case .rear: InterfaceText.value("Задняя"); case .side: InterfaceText.value("Боковая"); case .top: InterfaceText.value("Верхняя") } }
}

enum FreightPhase: String, Codable, CaseIterable {
    case published, awaitingConfirmation = "awaiting_confirmation", agreed, arrived, loaded
    case inTransit = "in_transit", unloaded, documentsReady = "documents_ready", closed, cancelled, dispute
    var title: String {
        switch self {
        case .published: InterfaceText.value("Приём предложений")
        case .awaitingConfirmation: InterfaceText.value("Ожидает перевозчика")
        case .agreed: InterfaceText.value("Рейс согласован")
        case .arrived: InterfaceText.value("Машина подана")
        case .loaded: InterfaceText.value("Груз принят")
        case .inTransit: InterfaceText.value("В пути")
        case .unloaded: InterfaceText.value("Груз выгружен")
        case .documentsReady: InterfaceText.value("Документы переданы")
        case .closed: InterfaceText.value("Рейс завершён")
        case .cancelled: InterfaceText.value("Отменён")
        case .dispute: InterfaceText.value("Инцидент / спор")
        }
    }
    var isActive: Bool { self != .closed && self != .cancelled }
    var isConfirmedForMap: Bool {
        [.agreed, .arrived, .loaded, .inTransit, .unloaded, .documentsReady].contains(self)
    }
    var canCancel: Bool { [.published, .awaitingConfirmation, .agreed, .arrived].contains(self) }
    var driverNext: FreightPhase? {
        switch self {
        case .agreed: .arrived
        case .arrived: .loaded
        case .loaded: .inTransit
        case .inTransit: .unloaded
        case .unloaded: .documentsReady
        default: nil
        }
    }
    var needsEvidence: Bool { [.loaded, .unloaded, .documentsReady].contains(self) }
}

struct CargoPlace: Codable, Identifiable, Equatable {
    var id: UUID = UUID()
    var name: String = "Грузовое место"
    var count: Int = 1
    var weightKg: Double = 100
    var lengthM: Double = 1.2
    var widthM: Double = 0.8
    var heightM: Double = 1
    var stackable: Bool = false
    var totalWeight: Double { weightKg * Double(count) }
    var volume: Double { lengthM * widthM * heightM * Double(count) }
    var valid: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && name.count <= 120 && (1...1000).contains(count)
        && [weightKg, lengthM, widthM, heightM].allSatisfy { $0.isFinite && $0 > 0 }
        && weightKg <= 10000 && lengthM <= 20 && widthM <= 5 && heightM <= 5
    }
}

struct FreightVehicle: Codable, Equatable {
    var carrier_id: String
    var plate: String
    var payload_kg: Double
    var length_m: Double
    var width_m: Double
    var height_m: Double
    var door_width_m: Double
    var door_height_m: Double
    var body: FreightBody
    var loading: FreightLoading
    var verified: Bool? = false
    var valid: Bool {
        !plate.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && plate.count <= 30
        && [payload_kg, length_m, width_m, height_m].allSatisfy { $0.isFinite && $0 > 0 }
        && payload_kg <= 10000 && length_m <= 20 && width_m <= 5 && height_m <= 5
        && (body == .flatbed || (door_width_m > 0 && door_height_m > 0 && door_width_m <= (loading == .rear ? width_m : length_m) && door_height_m <= (loading == .top ? width_m : height_m)))
    }
    // Candidate fit only: actual securing, load distribution and layout require the carrier's explicit confirmation.
    func matches(items: [CargoPlace], body requiredBody: FreightBody, loading requiredLoading: FreightLoading) -> Bool {
        guard valid, body == requiredBody, loading == requiredLoading, !items.isEmpty, items.allSatisfy(\.valid),
              items.reduce(0, { $0 + $1.totalWeight }) <= payload_kg,
              items.reduce(0, { $0 + $1.volume }) <= length_m * width_m * height_m else { return false }
        let footprint = items.filter { !$0.stackable }.reduce(0) { $0 + $1.lengthM * $1.widthM * Double($1.count) }
        guard footprint <= length_m * width_m else { return false }
        return items.allSatisfy { item in
            let fits = (item.lengthM <= length_m && item.widthM <= width_m) || (item.widthM <= length_m && item.lengthM <= width_m)
            let opening = body == .flatbed || openingCheck(for: item)?.fits == true
            return fits && opening && item.heightM <= height_m
        }
    }

    func openingCheck(for item: CargoPlace) -> FreightOpeningCheck? {
        guard body != .flatbed, valid, item.valid else { return nil }
        let axes: [(Double, Double)]
        if loading == .top {
            axes = [(item.lengthM, item.widthM), (item.widthM, item.lengthM)]
        } else {
            axes = [(min(item.lengthM, item.widthM), item.heightM)]
        }
        return axes.map {
            FreightOpeningCheck(cargoWidth: $0.0, cargoHeight: $0.1,
                                openingWidth: door_width_m, openingHeight: door_height_m)
        }.max { $0.margin < $1.margin }
    }

}

struct FreightOpeningCheck {
    let cargoWidth: Double
    let cargoHeight: Double
    let openingWidth: Double
    let openingHeight: Double

    var widthMargin: Double { openingWidth - cargoWidth }
    var heightMargin: Double { openingHeight - cargoHeight }
    var margin: Double { min(widthMargin, heightMargin) }
    var fits: Bool { margin >= 0 }
}

enum FreightMoney {
    static let pilotFee = 0
    static func futureFee(_ carrierPrice: Int) -> Int? {
        guard (1...100_000_000).contains(carrierPrice) else { return nil }
        return min(30000, (carrierPrice + 19) / 20)
    }
    static func format(_ value: Int) -> String { value.formatted(.number.grouping(.automatic)) + " ₸" }
}

enum FreightTrackCode {
    static func fallback(from id: String) -> String {
        let hex = id.lowercased().filter { $0.isHexDigit }
        let slice = String(hex.prefix(12))
        let number = UInt64(slice, radix: 16) ?? 0
        let nineDigits = number % 1_000_000_000
        return String(format: "KZ%09llu", nineDigits)
    }
}

struct FreightRequest: Codable, Identifiable {
    let id: String
    let track_number: String?
    let client_id: String
    let title: String
    let from_city: String
    let to_city: String
    let vehicle_class: FreightClass
    let body: FreightBody
    let loading: FreightLoading
    let items: [CargoPlace]
    let weight_kg: Double
    let pickup_at: Date
    let delivery_by: Date
    let bid_deadline: Date
    let created_at: Date
    let status: FreightPhase
    let selected_bid_id: String?
    let carrier_id: String?
    let agreed_price: Int?
    let service_fee: Int
    let confirmed_at: Date?
    let confirmation_by: Date?
    let previous_status: FreightPhase?
    let version: Int
    var displayTrackNumber: String {
        if let code = track_number?.trimmingCharacters(in: .whitespacesAndNewlines), !code.isEmpty {
            return code.uppercased()
        }
        return FreightTrackCode.fallback(from: id)
    }
    var route: String { "\(InterfaceText.value(from_city)) → \(InterfaceText.value(to_city))" }
    var awaitingExpired: Bool { status == .awaitingConfirmation && (confirmation_by ?? .distantFuture) <= Date() }
    var biddingOpen: Bool { status == .published }
}

struct FreightPrivateDetails: Codable {
    let request_id: String
    let pickup_address: String
    let delivery_address: String
    let contact: String
    let instructions: String
}

struct FreightBid: Codable, Identifiable {
    let id: String
    let request_id: String
    let carrier_id: String
    let amount: Int
    let terms: String
    let valid_until: Date
    let created_at: Date
    let request_version: Int
    let status: String
    let vehicle_snapshot: FreightVehicle
    var canSelect: Bool { status == "submitted" }
}

struct FreightEvent: Codable, Identifiable {
    let id: String
    let request_id: String
    let actor_id: String
    let status: FreightPhase
    let note: String
    let evidence_path: String?
    let created_at: Date
}

struct FreightReview: Codable, Identifiable {
    let id: String
    let request_id: String
    let client_id: String
    let carrier_id: String
    let rating: Int
    let comment: String
}
