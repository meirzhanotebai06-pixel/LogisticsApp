import SwiftUI

struct TariffsView: View {
    @Environment(\.dismiss) private var dismiss
    init(onSelectTariff: ((TariffType) -> Void)? = nil) {}
    var body: some View {
        NavigationStack {
            List {
                Section("Ориентиры бюджета · не оферта") {
                    ForEach(FreightClass.allCases) { kind in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(kind.title).font(.headline)
                            Text("\(kind.rate) ₸ за дорожный км; ориентировочный минимум \(FreightMoney.format(kind.minimum))")
                            Text("Полезная нагрузка и реальные габариты проверяются по конкретной машине.").font(.caption).foregroundStyle(.secondary)
                        }.padding(.vertical, 5)
                    }
                }
                Section("Как определяется цена") {
                    Text("Окончательную полную цену предлагают перевозчики. Заказчик сравнивает машину, сроки, подачу, налоги, погрузку, простой и порядок оплаты.")
                    Text("Без подтверждённого дорожного маршрута калькулятор не показывает сумму. Географическое расстояние по прямой не используется для цены.")
                    Text("Пилот бесплатный: сервисный сбор 0 ₸. Возможная будущая модель 5%, максимум 30 000 ₸, без минимума пока не действует.")
                }
                Section("Ограничения первой версии") {
                    Text("Один рейс, одна погрузка и одна выгрузка по Казахстану. Обычные сухие грузы до 10 тонн, которые помещаются в подходящую машину.")
                    Text("Специальные разрешения, опасные грузы, температурные перевозки и складское хранение не поддерживаются. Подача не гарантируется до подтверждения перевозчика.")
                }
            }.navigationTitle("Машины и цены")
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Закрыть") { dismiss() } } }
        }
    }
}
