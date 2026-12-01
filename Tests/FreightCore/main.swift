import Foundation

var checks = 0
func check(_ title: String, _ condition: @autoclosure () -> Bool) {
    precondition(condition(), title)
    checks += 1
    print("PASS \(title)")
}

check("missing road route never produces minimum quote", FreightClass.light.estimate(roadKm: nil) == nil)
check("zero route rejected", FreightClass.light.estimate(roadKm: 0) == nil)
check("NaN route rejected", FreightClass.light.estimate(roadKm: .nan) == nil)
check("infinite route rejected", FreightClass.light.estimate(roadKm: .infinity) == nil)
check("short route minimum", FreightClass.medium.estimate(roadKm: 10) == 80000)
check("road distance budget", FreightClass.medium.estimate(roadKm: 1200) == 540000)
check("no fixed fee minimum", FreightMoney.futureFee(40000) == 2000)
check("ceiling rounding", FreightMoney.futureFee(21) == 2)
check("fee maximum", FreightMoney.futureFee(800000) == 30000)
check("invalid money rejected", FreightMoney.futureFee(-1) == nil)
check("pilot is free", FreightMoney.pilotFee == 0)

let truck = FreightVehicle(carrier_id: "test", plate: "123ABC", payload_kg: 1500, length_m: 4.2, width_m: 2, height_m: 2, door_width_m: 1.9, door_height_m: 1.9, body: .curtain, loading: .rear)
var place = CargoPlace(weightKg: 1500, lengthM: 1.2, widthM: 0.8, heightM: 1)
check("exact payload accepted", truck.matches(items: [place], body: .curtain, loading: .rear))
place.weightKg = 1500.01
check("overweight rejected", !truck.matches(items: [place], body: .curtain, loading: .rear))
place.weightKg = 100; place.lengthM = 6
check("long light load rejected", !truck.matches(items: [place], body: .curtain, loading: .rear))
place.lengthM = 1; place.widthM = 4
check("horizontal rotation accepted", truck.matches(items: [place], body: .curtain, loading: .rear))
place.lengthM = 2; place.widthM = 2; place.heightM = 1
check("door narrower than load rejected", !truck.matches(items: [place], body: .curtain, loading: .rear))
place.lengthM = 1.2; place.widthM = 0.8; place.count = 9
check("unstackable footprint rejected", !truck.matches(items: [place], body: .curtain, loading: .rear))
place.count = 1
check("body mismatch rejected", !truck.matches(items: [place], body: .box, loading: .rear))
check("loading mismatch rejected", !truck.matches(items: [place], body: .curtain, loading: .side))
check("empty cargo rejected", !truck.matches(items: [], body: .curtain, loading: .rear))
place.weightKg = .nan
check("NaN weight rejected", !place.valid)
check("assignment is not in transit", FreightPhase.agreed.driverNext == .arrived)
check("cannot ordinarily cancel loaded cargo", !FreightPhase.loaded.canCancel)
check("unloading is not payment", FreightPhase.unloaded.driverNext == .documentsReady)
check("loading needs evidence", FreightPhase.loaded.needsEvidence)
let wideCargo = CargoPlace(weightKg: 100, lengthM: 2.08, widthM: 1.98, heightM: 1.2)
let narrowDoor = truck.openingCheck(for: wideCargo)
check("clearance reports the smaller horizontal side as cargo width", narrowDoor?.cargoWidth == 1.98)
check("clearance reports an eight-centimetre width deficit", abs((narrowDoor?.widthMargin ?? 0) + 0.08) < 0.00001)
check("width deficit agrees with the vehicle's candidate fit", narrowDoor?.fits == false && !truck.matches(items: [wideCargo], body: .curtain, loading: .rear))
var overhead = truck
overhead.loading = .top
overhead.door_width_m = 2.2
overhead.door_height_m = 1.1
let rotatedCargo = CargoPlace(weightKg: 100, lengthM: 0.8, widthM: 2.0, heightM: 1)
check("top loading selects the orientation that fits the opening", overhead.openingCheck(for: rotatedCargo)?.cargoWidth == 2 && overhead.openingCheck(for: rotatedCargo)?.fits == true)
var flatbed = truck
flatbed.body = .flatbed
check("open platforms have no aperture assessment", flatbed.openingCheck(for: wideCargo) == nil)
check("invalid cargo has no aperture assessment", truck.openingCheck(for: place) == nil)
let fallbackA = FreightTrackCode.fallback(from: "123e4567-e89b-12d3-a456-426614174000")
let fallbackB = FreightTrackCode.fallback(from: "987e6543-e21b-12d3-a456-426614174999")
check("track code fallback uses KZ + 9 digits format", fallbackA.hasPrefix("KZ") && fallbackA.count == 11 && fallbackA != fallbackB)
check("confirmed phase map visibility", !FreightPhase.published.isConfirmedForMap && !FreightPhase.awaitingConfirmation.isConfirmedForMap && FreightPhase.agreed.isConfirmedForMap && FreightPhase.inTransit.isConfirmedForMap)
print("\(checks) freight core checks passed")
