import SwiftUI
import Supabase

struct FreightRequestForm: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @EnvironmentObject private var auth: AuthService
    @AppStorage("interfaceLanguage") private var language = "kk"
    @StateObject private var service = FreightService()
    @State private var draftOwner: String?
    @State private var draft = Self.emptyDraft()
    @State private var operation = UUID()
    @State private var busy = false
    @State private var frozenDraft: FreightDraft?
    @State private var pending: [Attempt] = []
    @State private var publishedTrackNumber: String?
    @State private var publicationAlert = false
    @State private var leaveAfterPublication = false
    @State private var statusNotice: LocalizedStringKey?
    @State private var editingPending: Attempt?
    @FocusState private var titleFocused: Bool
    @State private var titleTouched = false

    private var totalPlacesCount: Int {
        draft.items.reduce(0) { $0 + $1.count }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                topBar

                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Новая перевозка")
                                .font(.system(size: 30, weight: .heavy))
                                .tracking(-0.5)
                                .accessibilityAddTraits(.isHeader)

                            Text("Грузовая заявка на один рейс")
                                .font(.caption.weight(.bold))
                                .textCase(.uppercase)
                                .tracking(0.5)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 4)

                        publicationStatus

                        Group {
                            cargoTitleCard
                            routeSelectionCard
                            cargoPlacesCard
                            summaryAndVehicleCard
                            addressesCard
                            pricingAndRulesCard
                        }
                        .disabled(frozenDraft != nil)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 28)
                }
                .scrollIndicators(.hidden)
                .scrollDismissesKeyboard(.interactively)
            }
            .disabled(busy)
            .background(LogisticsTint.canvas(in: colorScheme).ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .safeAreaInset(edge: .bottom) {
                submissionBar
            }
            .alert("Заявка опубликована", isPresented: $publicationAlert) {
                Button(LocalizedStringKey(leaveAfterPublication ? "К заявкам" : "Понятно")) {
                    if leaveAfterPublication { dismiss() }
                }
            } message: {
                if let publishedTrackNumber {
                    Text("Трек-номер: \(publishedTrackNumber)")
                }
            }
            .alert("Публикация не подтверждена", isPresented: Binding(get: { service.error != nil }, set: { if !$0 { service.error = nil } })) {
                Button("Понятно") { service.error = nil }
            } message: {
                Text(service.error ?? "")
            }
            .confirmationDialog("Заменить текущий черновик?", isPresented: Binding(
                get: { editingPending != nil }, set: { if !$0 { editingPending = nil } }
            ), titleVisibility: .visible) {
                if let editingPending {
                    Button("Открыть черновик") {
                        draft = editingPending.draft
                        operation = UUID()
                        pending.removeAll { $0.id == editingPending.id }
                        self.editingPending = nil
                        statusNotice = nil
                        saveDraft()
                    }
                }
                Button("Отмена", role: .cancel) { editingPending = nil }
            }
            .task {
                guard draftOwner == nil, let id = auth.currentUser?.id else { return }
                draftOwner = id.lowercased()
                restoreDraft()
                await checkRestoredPublication()
            }
            .onDisappear { saveDraft() }
        }
        .environment(\.locale, Locale(identifier: language))
        .interactiveDismissDisabled(busy)
    }

    // MARK: - Top Navigation Bar

    private var topBar: some View {
        HStack {
            Button {
                saveDraft()
                dismiss()
            } label: {
                Text("Закрыть")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(LogisticsTint.control(in: colorScheme))
                    .frame(minHeight: 44)
            }
            .buttonStyle(.plain)
            .disabled(busy)

            Spacer()

            LanguagePillMenu()
        }
        .padding(.horizontal, 18)
        .padding(.top, 8)
        .padding(.bottom, 4)
    }

    // MARK: - Card 1: Cargo Title

    /// Поле выделяется, только когда пользователь уже его прошёл или заполняет остальную заявку.
    private var showTitleError: Bool {
        frozenDraft == nil && !draft.titleValid
            && (titleTouched || ![draft.pickup_address, draft.delivery_address, draft.contact].allSatisfy(\.isEmpty))
    }

    private var cargoTitleCard: some View {
        stitchCard {
            VStack(alignment: .leading, spacing: 8) {
                sectionHeader("Наименование груза")

                TextField("Наименование груза", text: $draft.title, prompt: Text("Например, складское оборудование"))
                    .font(.body.weight(.semibold))
                    .accessibilityIdentifier("freight.draft.title")
                    .focused($titleFocused)
                    .onChange(of: titleFocused) { _, focused in
                        if !focused { titleTouched = true }
                    }

                if showTitleError {
                    Label("Укажите название груза: от 3 до 160 символов.", systemImage: "exclamationmark.triangle.fill")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.red)
                        .accessibilityIdentifier("freight.draft.title.error")
                }

                if FeatureFlag.cargoCategorySuggestion.isEnabled,
                   let suggestion = CargoClassifier.classify(draft.title) {
                    CargoSuggestionLabel(suggestion: suggestion)
                }
            }
        }
        .overlay {
            if showTitleError {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(.red, lineWidth: 1.5)
                    .allowsHitTesting(false)
            }
        }
    }

    // MARK: - Card 2: Route Selection

    private var routeSelectionCard: some View {
        stitchCard {
            VStack(alignment: .leading, spacing: 12) {
                ZStack(alignment: .leading) {
                    VStack(spacing: 0) {
                        Spacer().frame(height: 36)
                        GeometryReader { geo in
                            Path { path in
                                path.move(to: CGPoint(x: 17, y: 0))
                                path.addLine(to: CGPoint(x: 17, y: geo.size.height))
                            }
                            .stroke(style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                            .foregroundStyle(Color.secondary.opacity(0.4))
                        }
                        Spacer().frame(height: 36)
                    }
                    .frame(width: 34)
                    .accessibilityHidden(true)

                    VStack(spacing: 12) {
                        cityRow(
                            label: "Город погрузки",
                            selection: $draft.from_city,
                            dotColor: LogisticsTint.primary,
                            badgeTitle: "Объект отправителя",
                            tintedBadge: true
                        )

                        Divider().padding(.leading, 46).opacity(0.6)

                        cityRow(
                            label: "Город выгрузки",
                            selection: $draft.to_city,
                            dotColor: .orange,
                            badgeTitle: "Объект получателя",
                            tintedBadge: false
                        )
                    }
                }

                if draft.from_city == draft.to_city {
                    Label("Для этой версии выберите разные города Казахстана.", systemImage: "exclamationmark.triangle.fill")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.red)
                }
            }
        }
    }

    private func cityRow(
        label: LocalizedStringKey,
        selection: Binding<String>,
        dotColor: Color,
        badgeTitle: LocalizedStringKey,
        tintedBadge: Bool
    ) -> some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(dotColor.opacity(0.12))
                    .frame(width: 34, height: 34)
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(dotColor.opacity(0.28), lineWidth: 1)
                    .frame(width: 34, height: 34)
                Circle()
                    .fill(dotColor)
                    .frame(width: 9, height: 9)
                    .overlay {
                        Circle().strokeBorder(dotColor.opacity(0.25), lineWidth: 5)
                    }
            }
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(.system(size: 11, weight: .bold))
                    .textCase(.uppercase)
                    .tracking(0.4)
                    .foregroundStyle(.secondary)

                Menu {
                    Picker(label, selection: selection) {
                        ForEach(FreightCities.names, id: \.self) { city in
                            Text(LocalizedStringKey(city)).tag(city)
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Text(LocalizedStringKey(selection.wrappedValue))
                            .font(.body.weight(.semibold))
                            .foregroundStyle(.primary)
                        Image(systemName: "chevron.down")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    .frame(minHeight: 30)
                }
            }

            Spacer(minLength: 6)

            Text(badgeTitle)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(tintedBadge ? LogisticsTint.control(in: colorScheme) : .secondary)
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(
                    tintedBadge
                        ? LogisticsTint.primary.opacity(0.12)
                        : LogisticsTint.recessed(in: colorScheme),
                    in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                )
                .lineLimit(1)
        }
    }

    // MARK: - Card 3: Cargo Places & Specs (without pallet/box/bag preset picker)

    private var cargoPlacesCard: some View {
        stitchCard {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    sectionHeader("Грузовые места · масса с упаковкой")
                    Spacer()
                    Text("\(draft.items.count)")
                        .font(.caption2.weight(.bold).monospacedDigit())
                        .foregroundStyle(LogisticsTint.control(in: colorScheme))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(LogisticsTint.primary.opacity(0.12), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                }

                ForEach(Array($draft.items.enumerated()), id: \.element.id) { index, $item in
                    if index > 0 {
                        Divider().padding(.vertical, 4)
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("Тип места")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            Spacer()
                            TextField("Тип места", text: $item.name)
                                .font(.subheadline.weight(.semibold))
                                .multilineTextAlignment(.trailing)
                                .frame(maxWidth: 200, minHeight: 40)
                        }

                        Divider().opacity(0.5)

                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Саны")
                                    .font(.subheadline.weight(.semibold))
                                Text("Количество: \(item.count)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }

                            Spacer()

                            HStack(spacing: 12) {
                                Button {
                                    if item.count > 1 { item.count -= 1 }
                                } label: {
                                    Image(systemName: "minus")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(item.count > 1 ? Color.orange : .secondary)
                                        .frame(width: 34, height: 34)
                                        .background(LogisticsTint.card(in: colorScheme), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                                        .overlay {
                                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                                .strokeBorder(LogisticsTint.cardBorder(in: colorScheme), lineWidth: 1)
                                        }
                                }
                                .buttonStyle(.plain)
                                .disabled(item.count <= 1)
                                .accessibilityLabel(Text("−"))

                                Text("\(item.count)")
                                    .font(.body.weight(.bold).monospacedDigit())
                                    .frame(minWidth: 28)

                                Button {
                                    if item.count < 1000 { item.count += 1 }
                                } label: {
                                    Image(systemName: "plus")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(LogisticsTint.control(in: colorScheme))
                                        .frame(width: 34, height: 34)
                                        .background(LogisticsTint.card(in: colorScheme), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                                        .overlay {
                                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                                .strokeBorder(LogisticsTint.cardBorder(in: colorScheme), lineWidth: 1)
                                        }
                                }
                                .buttonStyle(.plain)
                                .disabled(item.count >= 1000)
                                .accessibilityLabel(Text("+"))
                            }
                            .padding(4)
                            .background(LogisticsTint.recessed(in: colorScheme), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }

                        Divider().opacity(0.5)

                        FreightNumberField("Масса одного места, кг", $item.weightKg, unitSuffix: "кг")

                        Divider().opacity(0.5)

                        VStack(alignment: .leading, spacing: 8) {
                            sectionHeader("Өлшемдері (Д × Ш × В)")

                            ViewThatFits(in: .horizontal) {
                                HStack(spacing: 8) {
                                    FreightNumberField("Длина, м", $item.lengthM, compact: true, unitSuffix: "м")
                                    FreightNumberField("Ширина, м", $item.widthM, compact: true, unitSuffix: "м")
                                    FreightNumberField("Высота, м", $item.heightM, compact: true, unitSuffix: "м")
                                }
                                VStack(spacing: 8) {
                                    FreightNumberField("Длина, м", $item.lengthM, unitSuffix: "м")
                                    FreightNumberField("Ширина, м", $item.widthM, unitSuffix: "м")
                                    FreightNumberField("Высота, м", $item.heightM, unitSuffix: "м")
                                }
                            }
                        }

                        Divider().opacity(0.5)

                        Toggle(isOn: $item.stackable) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Разрешено штабелировать")
                                    .font(.subheadline.weight(.semibold))
                                Text(item.stackable ? "Штабелирование разрешено" : "Не штабелировать")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .tint(LogisticsTint.primary)

                        if draft.items.count > 1 {
                            Button(role: .destructive) {
                                draft.items.removeAll { $0.id == item.id }
                            } label: {
                                Label("Удалить этот тип мест", systemImage: "trash")
                                    .font(.caption.weight(.semibold))
                                    .frame(minHeight: 38)
                            }
                            .buttonStyle(.plain)
                            .foregroundStyle(.red)
                        }
                    }
                }

                if draft.items.count < 20 {
                    Divider().opacity(0.5)
                    Button {
                        draft.items.append(CargoPlace(name: InterfaceText.value("Грузовое место")))
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "plus")
                                .font(.caption.weight(.bold))
                            Text("Добавить тип грузовых мест")
                                .font(.subheadline.weight(.semibold))
                        }
                        .foregroundStyle(LogisticsTint.control(in: colorScheme))
                        .frame(maxWidth: .infinity, minHeight: 42)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - Card 4: Summary & Vehicle Class

    private var summaryAndVehicleCard: some View {
        stitchCard {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title3)
                        .foregroundStyle(LogisticsTint.control(in: colorScheme))
                        .accessibilityHidden(true)

                    Text("Общая масса: \(draft.weight, specifier: "%.0f") кг")
                        .font(.subheadline.weight(.bold).monospacedDigit())

                    Spacer()

                    Text("Количество: \(totalPlacesCount)")
                        .font(.caption2.weight(.semibold).monospacedDigit())
                        .foregroundStyle(.orange)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                }
                .padding(12)
                .background(LogisticsTint.primary.opacity(colorScheme == .dark ? 0.16 : 0.09), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(LogisticsTint.primary.opacity(0.20), lineWidth: 1)
                }

                pickerMenuRow(title: "Класс машины", valueText: draft.vehicle_class.title) {
                    Picker("Класс машины", selection: $draft.vehicle_class) {
                        ForEach(FreightClass.allCases) { Text($0.title).tag($0) }
                    }
                }

                Divider().opacity(0.5)

                pickerMenuRow(title: "Кузов", valueText: draft.body.title) {
                    Picker("Кузов", selection: $draft.body) {
                        ForEach(FreightBody.allCases) { Text($0.title).tag($0) }
                    }
                }

                Divider().opacity(0.5)

                pickerMenuRow(title: "Погрузка", valueText: draft.loading.title) {
                    Picker("Погрузка", selection: $draft.loading) {
                        ForEach(FreightLoading.allCases) { Text($0.title).tag($0) }
                    }
                }

                if draft.weight > Double(draft.vehicle_class.rawValue) {
                    Label("Вес превышает выбранный класс машины.", systemImage: "exclamationmark.triangle.fill")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.red)
                }
            }
        }
    }

    private func pickerMenuRow<MenuContent: View>(
        title: LocalizedStringKey,
        valueText: String,
        @ViewBuilder menuContent: () -> MenuContent
    ) -> some View {
        HStack {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)

            Spacer()

            Menu {
                menuContent()
            } label: {
                HStack(spacing: 6) {
                    Text(verbatim: valueText)
                        .font(.subheadline.weight(.bold))
                    Image(systemName: "chevron.down")
                        .font(.caption.weight(.bold))
                }
                .foregroundStyle(LogisticsTint.control(in: colorScheme))
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(LogisticsTint.primary.opacity(0.10), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .strokeBorder(LogisticsTint.primary.opacity(0.22), lineWidth: 1)
                }
            }
        }
    }

    // MARK: - Card 5: Addresses & Contact (without schedule date pickers)

    private var addressesCard: some View {
        stitchCard {
            VStack(alignment: .leading, spacing: 12) {
                sectionHeader("Точки и условия · только сторонам рейса")

                styledFieldRow(title: "Полный адрес погрузки", text: $draft.pickup_address, vertical: true)
                Divider().opacity(0.5)
                styledFieldRow(title: "Полный адрес выгрузки", text: $draft.delivery_address, vertical: true)
                Divider().opacity(0.5)
                styledFieldRow(title: "Телефон и контактное лицо", text: $draft.contact, vertical: false)
                Divider().opacity(0.5)
                styledFieldRow(title: "Рампа, пропуск, техника, крепление и ограничения", text: $draft.instructions, vertical: true)
            }
        }
    }

    private func styledFieldRow(title: LocalizedStringKey, text: Binding<String>, vertical: Bool) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            if vertical {
                TextField(title, text: text, axis: .vertical)
                    .font(.subheadline)
                    .frame(minHeight: 36)
            } else {
                TextField(title, text: text)
                    .font(.subheadline)
                    .frame(minHeight: 36)
            }
        }
    }

    // MARK: - Card 6: Pricing & Disclaimers

    private var pricingAndRulesCard: some View {
        stitchCard {
            VStack(alignment: .leading, spacing: 8) {
                sectionHeader("Цена")
                Text("Точную цену рейса предложат перевозчики. Публикация не гарантирует подачу машины.")
                    .font(.subheadline)
                Text("Дорожный маршрут пока не подтверждён — расчёт бюджета недоступен. Расстояние по прямой для цены не используется.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("Пилот: сервисный сбор 0 ₸. Оплату перевозки стороны согласуют в предложении.")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(LogisticsTint.control(in: colorScheme))
                Divider().opacity(0.5)
                Text("Только обычные сухие грузы в пределах машины. Опасные, температурные и требующие специальных разрешений перевозки не поддерживаются.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - Helpers

    private func sectionHeader(_ key: LocalizedStringKey) -> some View {
        Text(key)
            .font(.system(size: 11, weight: .bold))
            .textCase(.uppercase)
            .tracking(0.45)
            .foregroundStyle(.secondary)
    }

    private func stitchCard<CardContent: View>(@ViewBuilder content: () -> CardContent) -> some View {
        content()
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                LogisticsTint.card(in: colorScheme),
                in: RoundedRectangle(cornerRadius: 20, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(LogisticsTint.cardBorder(in: colorScheme), lineWidth: 1)
            }
            .shadow(color: .black.opacity(colorScheme == .dark ? 0 : 0.03), radius: 10, x: 0, y: 4)
    }

    private var submissionBar: some View {
        VStack(spacing: 6) {
            if frozenDraft == nil && !draft.valid {
                Text("Заполните данные груза, адреса и контакт.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            AccessSubmit(
                title: frozenDraft == nil ? "Опубликовать и получить предложения" : "Проверить статус отправки",
                busy: busy,
                icon: frozenDraft == nil ? "plus" : "arrow.clockwise"
            ) {
                Task {
                    if let frozenDraft {
                        await resolve(Attempt(id: operation, draft: frozenDraft), resend: false)
                    } else {
                        await publish()
                    }
                }
            }
            .disabled(busy || (frozenDraft == nil && !draft.valid))
            .accessibilityIdentifier("freight.draft.submit")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial)
    }

    @ViewBuilder
    private var publicationStatus: some View {
        if let frozenDraft {
            stitchCard {
                VStack(alignment: .leading, spacing: 10) {
                    sectionHeader("Статус публикации")
                    Label("Отправка ещё не подтверждена", systemImage: "clock.arrow.circlepath")
                        .font(.headline)
                    Text("Можно проверить отправку, повторить её или перейти к новой заявке. Предыдущая отправка сохранится.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    HStack(spacing: 12) {
                        Button("Повторить отправку", systemImage: "arrow.clockwise") {
                            Task { await resolve(Attempt(id: operation, draft: frozenDraft), resend: true) }
                        }
                        .buttonStyle(.bordered)

                        Button("Начать новую заявку", systemImage: "plus.square") {
                            pending.append(Attempt(id: operation, draft: frozenDraft))
                            resetDraft()
                            statusNotice = nil
                            saveDraft()
                        }
                        .buttonStyle(.bordered)
                        .accessibilityIdentifier("freight.draft.startNew")
                    }
                    .font(.subheadline.weight(.semibold))
                }
            }
            .tint(LogisticsTint.control(in: colorScheme))
        }
        if !pending.isEmpty {
            stitchCard {
                VStack(alignment: .leading, spacing: 10) {
                    sectionHeader("Предыдущие отправки")
                    ForEach(pending) { attempt in
                        DisclosureGroup {
                            VStack(alignment: .leading, spacing: 8) {
                                Text(FreightTrackCode.fallback(from: attempt.id.uuidString))
                                    .font(.caption.monospaced())
                                    .textSelection(.enabled)
                                if attempt.rejected {
                                    Button("Открыть черновик", systemImage: "pencil") { editingPending = attempt }
                                        .disabled(frozenDraft != nil)
                                } else {
                                    Button("Проверить статус отправки") {
                                        Task { await resolve(attempt, resend: false) }
                                    }
                                    Button("Повторить отправку") {
                                        Task { await resolve(attempt, resend: true) }
                                    }
                                }
                            }
                            .padding(.top, 4)
                        } label: {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(attempt.draft.title).font(.subheadline.weight(.semibold))
                                Text(LocalizedStringKey(attempt.rejected ? "Требуется исправление" : "Отправка ещё не подтверждена"))
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .tint(LogisticsTint.control(in: colorScheme))
        }
        if let statusNotice {
            Text(statusNotice)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)
        }
    }

    private func publish() async {
        guard ownsDraft, !busy, frozenDraft == nil, draft.valid else { return }
        var outgoing = draft
        outgoing.refreshDefaultSchedule()
        draft = outgoing
        let attempt = Attempt(id: operation, draft: outgoing)
        frozenDraft = attempt.draft
        statusNotice = nil
        saveDraft()
        busy = true
        defer { busy = false }
        await send(attempt)
    }

    private func checkRestoredPublication() async {
        guard let frozenDraft, let draftOwner else { return }
        let attempt = Attempt(id: operation, draft: frozenDraft)
        if let created = try? await service.findRequest(attempt.id, ownerID: draftOwner),
           ownsDraft, !Task.isCancelled, !busy, attempt.id == operation, self.frozenDraft != nil {
            finish(attempt, trackNumber: created.displayTrackNumber)
        }
    }

    private func resolve(_ attempt: Attempt, resend: Bool) async {
        guard ownsDraft, !busy, let draftOwner else { return }
        busy = true
        statusNotice = nil
        defer { busy = false }
        do {
            if let created = try await service.findRequest(attempt.id, ownerID: draftOwner) {
                guard ownsDraft else { return }
                finish(attempt, trackNumber: created.displayTrackNumber)
                return
            }
        } catch {
            if !resend {
                service.report(error, action: "check_publication")
                return
            }
        }
        if resend {
            await send(attempt)
        } else {
            statusNotice = "Заявка пока не найдена. Можно повторить отправку."
        }
    }

    private func send(_ attempt: Attempt) async {
        guard ownsDraft, !Task.isCancelled else { return }
        do {
            try await service.publish(id: attempt.id, draft: attempt.draft)
            let created = try? await service.findRequest(attempt.id, ownerID: draftOwner)
            finish(attempt, trackNumber: created?.displayTrackNumber)
        } catch {
            guard !Task.isCancelled else { return }
            if service.isDefiniteRejection(error) {
                if attempt.id == operation {
                    frozenDraft = nil
                    operation = UUID()
                } else if let index = pending.firstIndex(where: { $0.id == attempt.id }) {
                    pending[index].rejected = true
                }
                saveDraft()
            }
            service.report(error, action: "publish")
        }
    }

    private func finish(_ attempt: Attempt, trackNumber: String?) {
        leaveAfterPublication = attempt.id == operation
        if leaveAfterPublication { resetDraft() }
        pending.removeAll { $0.id == attempt.id }
        statusNotice = nil
        saveDraft()
        publishedTrackNumber = trackNumber ?? FreightTrackCode.fallback(from: attempt.id.uuidString)
        publicationAlert = true
    }

    private static func emptyDraft() -> FreightDraft {
        FreightDraft(items: [CargoPlace(name: InterfaceText.value("Грузовое место"))])
    }

    private func resetDraft() {
        operation = UUID()
        draft = Self.emptyDraft()
        frozenDraft = nil
        titleTouched = false
    }

    private struct Attempt: Codable, Identifiable {
        let id: UUID
        let draft: FreightDraft
        var rejected = false
    }

    private struct Stored: Codable {
        let id: UUID
        let draft: FreightDraft
        let frozen: Bool
        let pending: [Attempt]?
    }

    private var ownsDraft: Bool {
        guard let draftOwner else { return false }
        return auth.currentUser?.id.lowercased() == draftOwner
    }

    private func saveDraft() {
        guard let draftOwner else { return }
        let stored = Stored(id: operation, draft: frozenDraft ?? draft, frozen: frozenDraft != nil, pending: pending)
        if let data = try? JSONEncoder().encode(stored) {
            UserDefaults.standard.set(data, forKey: "freightDraft.v1.\(draftOwner)")
        }
    }

    private func restoreDraft() {
        guard let draftOwner, let data = UserDefaults.standard.data(forKey: "freightDraft.v1.\(draftOwner)") else { return }
        if let stored = try? JSONDecoder().decode(Stored.self, from: data) {
            operation = stored.id; draft = stored.draft
            if stored.frozen { frozenDraft = stored.draft }
            pending = stored.pending ?? []
        }
    }
}

struct AdminTruckForm: View {
    let driver: AppUser
    @State private var source = ""
    @Environment(\.dismiss) private var dismiss
    @StateObject private var service = FreightService()
    @State private var vehicle = FreightVehicle(carrier_id: "", plate: "", payload_kg: 0, length_m: 0, width_m: 0, height_m: 0, door_width_m: 0, door_height_m: 0, body: .curtain, loading: .rear)
    @State private var busy = true
    @State private var loaded = false

    var body: some View {
        NavigationStack {
            Form {
                MeasurementSection(carrier: driver.id, plate: driver.vehicleInfo?.plateNumber ?? "", admin: true)
                Section("Конкретная машина") {
                    Text(vehicle.plate)
                    FreightNumberField("Полезная нагрузка по документам, кг", $vehicle.payload_kg)
                    FreightNumberField("Внутренняя длина, м", $vehicle.length_m)
                    FreightNumberField("Внутренняя ширина, м", $vehicle.width_m)
                    FreightNumberField("Внутренняя высота, м", $vehicle.height_m)
                    if vehicle.body != .flatbed {
                        FreightNumberField(vehicle.loading == .rear ? "Ширина загрузочного проёма, м" : "Длина проёма, м", $vehicle.door_width_m)
                        FreightNumberField(vehicle.loading == .top ? "Ширина загрузочного проёма, м" : "Высота загрузочного проёма, м", $vehicle.door_height_m)
                    }
                    Picker("Кузов", selection: $vehicle.body) { ForEach(FreightBody.allCases) { Text($0.title).tag($0) } }
                    Picker("Погрузка", selection: $vehicle.loading) { ForEach(FreightLoading.allCases) { Text($0.title).tag($0) } }
                }
                Section {
                    Text("Сверьте параметры с документами и замерами конкретной машины.")
                    TextField("Источник размеров и грузоподъёмности", text: $source)
                    Button("Сохранить параметры") { Task { await save() } }
                        .disabled(source.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !vehicle.valid || busy || !loaded)
                    if !loaded && !busy { Button("Повторить загрузку") { Task { await load() } } }
                }
            }
            .disabled(busy)
            .navigationTitle("Грузовая машина")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Закрыть") { dismiss() } } }
            .task { await load() }
            .alert("Ошибка", isPresented: Binding(get: { service.error != nil }, set: { if !$0 { service.error = nil } })) {
                Button("Понятно") { service.error = nil }
            } message: {
                Text(service.error ?? "")
            }
        }
    }

    private func load() async {
        let plate = driver.vehicleInfo?.plateNumber ?? ""
        if let existing: [FreightVehicle] = try? await SupabaseManager.client
            .from("freight_vehicles")
            .select()
            .eq("carrier_id", value: driver.id)
            .limit(1)
            .execute()
            .value,
           let saved = existing.first {
            vehicle = saved
            if !plate.isEmpty { vehicle.plate = plate }
        } else {
            vehicle.plate = plate
            vehicle.carrier_id = driver.id
        }
        loaded = true
        busy = false
    }

    private func save() async {
        busy = true
        defer { busy = false }
        do {
            var versions: [String: String] = [:]
            for type in DocumentType.allCases {
                versions[type.rawValue] = driver.vehicleInfo?.documents?.document(for: type)?.revision?.uuidString.lowercased()
            }
            try await service.publishTruck(vehicle, source: source, documents: versions)
            dismiss()
        } catch { service.report(error, action: "publish_truck") }
    }
}

struct ApprovedTruckCard: View {
    let driverID: String
    @State private var vehicle: FreightVehicle?
    @StateObject private var service = FreightService()

    var body: some View {
        Section("Мой транспорт") {
            if let v = vehicle, v.verified == true {
                Text(v.plate).font(.headline)
                Text(v.body.title + " · " + v.loading.title)
                Text("\(v.payload_kg, specifier: "%.0f") кг")
                Text("\(v.length_m, specifier: "%.2f") × \(v.width_m, specifier: "%.2f") × \(v.height_m, specifier: "%.2f") м")
                if v.body != .flatbed { LabeledContent("Проём", value: "\(v.door_width_m) × \(v.door_height_m) м") }
            } else if service.error != nil {
                Button("Повторить загрузку") { Task { await refresh() } }
            } else {
                Text("Характеристики появятся после проверки документов.")
            }
        }
        .task(id: driverID) {
            while !Task.isCancelled {
                await refresh()
                do { try await Task.sleep(for: .seconds(20)) } catch { break }
            }
        }
    }

    private func refresh() async {
        do { vehicle = try await service.vehicle(driverID); service.error = nil }
        catch { vehicle = nil; service.report(error, action: "vehicle") }
    }
}

private struct FreightNumberField: View {
    let title: String
    let compact: Bool
    let unitSuffix: String?
    @Binding var value: Double
    @State private var input: String
    @FocusState private var editing: Bool
    @Environment(\.colorScheme) private var colorScheme

    init(_ title: String, _ value: Binding<Double>, compact: Bool = false, unitSuffix: String? = nil) {
        self.title = title
        self.compact = compact
        self.unitSuffix = unitSuffix
        _value = value
        _input = State(initialValue: value.wrappedValue == 0 ? "" : value.wrappedValue.formatted(.number.grouping(.never).locale(InterfaceText.locale)))
    }

    var body: some View {
        if compact {
            VStack(alignment: .leading, spacing: 4) {
                Text(LocalizedStringKey(title))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    editor
                        .font(.body.weight(.bold).monospacedDigit())
                    if let unitSuffix {
                        Text(LocalizedStringKey(unitSuffix))
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(
                LogisticsTint.recessed(in: colorScheme),
                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(LogisticsTint.cardBorder(in: colorScheme), lineWidth: 1)
            }
        } else {
            HStack(spacing: 6) {
                Text(LocalizedStringKey(title))
                    .font(.subheadline.weight(.medium))
                Spacer()
                editor
                    .font(.body.weight(.semibold).monospacedDigit())
                    .multilineTextAlignment(.trailing)
                if let unitSuffix {
                    Text(LocalizedStringKey(unitSuffix))
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var editor: some View {
        TextField(LocalizedStringKey(title), text: $input)
            .keyboardType(.decimalPad)
            .frame(minWidth: compact ? 42 : 68, maxWidth: compact ? .infinity : 120, minHeight: compact ? 28 : 40)
            .focused($editing)
            .onChange(of: input) { _, text in
                value = Double(text.replacingOccurrences(of: ",", with: ".")) ?? 0
            }
            .onChange(of: value) { _, number in
                if !editing && (Double(input.replacingOccurrences(of: ",", with: ".")) ?? 0) != number {
                    input = number == 0 ? "" : number.formatted(.number.grouping(.never).locale(InterfaceText.locale))
                }
            }
    }
}
