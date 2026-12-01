import SwiftUI
import UniformTypeIdentifiers

struct FreightDetailView: View {
    @EnvironmentObject private var auth: AuthService
    @Environment(\.openURL) private var openURL
    @StateObject private var service = FreightService()
    @State var request: FreightRequest
    @State private var bids: [FreightBid] = []
    @State private var events: [FreightEvent] = []
    @State private var privateDetails: FreightPrivateDetails?
    @State private var review: FreightReview?
    @State private var driverVehicle: FreightVehicle?
    @State private var loading = false
    @State private var ready = false
    @State private var showBid = false
    @State private var showVehicleSheet = false
    @State private var checkingOpening: FreightBid?
    @State private var comparingBids = false
    @State private var copiedTrack = false
    @Environment(\.colorScheme) private var colorScheme
    @State private var choosing: FreightBid?
    @State private var action: FreightPhase?
    @State private var rating = 5
    @State private var reviewComment = ""

    private var isOwner: Bool { request.client_id.lowercased() == auth.currentUser?.id.lowercased() }
    private var isCarrier: Bool { request.carrier_id?.lowercased() == auth.currentUser?.id.lowercased() }
    private var isAdmin: Bool { auth.currentUser?.userType == .admin }
    private var isMember: Bool { isOwner || isCarrier || isAdmin }
    private var isDriver: Bool { auth.currentUser?.userType == .driver }
    private var isDriverTruckVerified: Bool { driverVehicle?.verified == true }
    private var comparableBids: [FreightBid] { bids.filter(\.canSelect).sorted { $0.amount < $1.amount } }

    var body: some View {
        List {
            Section {
                Text(request.title).font(.title2.bold())
                Text(request.route).font(.headline)

                Button {
                    UIPasteboard.general.string = request.displayTrackNumber
                    copiedTrack = true
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Трек-номер")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text(verbatim: request.displayTrackNumber)
                                .font(.headline.monospaced())
                                .foregroundStyle(LogisticsTint.control(in: colorScheme))
                        }
                        Spacer()
                        Label(
                            LocalizedStringKey(copiedTrack ? "Трек-номер скопирован" : "Скопировать"),
                            systemImage: copiedTrack ? "checkmark" : "doc.on.doc"
                        )
                        .font(.caption.weight(.semibold))
                    }
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                }
                .buttonStyle(.borderless)
                .tint(LogisticsTint.control(in: colorScheme))
                .accessibilityIdentifier("freight.copyTrack")

                Text(request.status.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(LogisticsTint.control(in: colorScheme))

                if request.awaitingExpired {
                    Text("Перевозчик не подтвердил рейс вовремя. Отмените заявку или обратитесь к оператору.")
                        .foregroundStyle(.orange)
                }

                Text("\(request.weight_kg, specifier: "%.0f") кг · \(request.vehicle_class.title) · \(request.body.title) · \(request.loading.title)")
                ForEach(request.items) { item in
                    Text("\(item.name): \(item.count) × \(item.weightKg, specifier: "%.0f") кг; \(item.lengthM, specifier: "%.2f") × \(item.widthM, specifier: "%.2f") × \(item.heightM, specifier: "%.2f") м. \(InterfaceText.value(item.stackable ? "Штабелирование разрешено" : "Не штабелировать"))")
                        .font(.subheadline)
                }
            }

            if let details = privateDetails {
                Section("Точки и контакт · доступны сторонам") {
                    LabeledContent("Погрузка", value: details.pickup_address)
                    LabeledContent("Выгрузка", value: details.delivery_address)
                    Text(details.contact).textSelection(.enabled)
                    if !details.instructions.isEmpty { Text(details.instructions) }
                    Text("Это объекты отправителя и получателя, не склады сервиса.").font(.caption).foregroundStyle(.secondary)
                }
            }

            if let price = request.agreed_price {
                Section("Согласованные условия") {
                    LabeledContent("Перевозчику", value: FreightMoney.format(price))
                    LabeledContent("Сервисный сбор пилота", value: FreightMoney.format(request.service_fee))
                    LabeledContent("Всего", value: FreightMoney.format(price + request.service_fee)).fontWeight(.semibold)
                    if let bid = bids.first(where: { $0.id == request.selected_bid_id }) {
                        Text(bid.terms)
                        Text("Машина: \(bid.vehicle_snapshot.plate), \(bid.vehicle_snapshot.body.title)")
                    }
                    Text("Оплата по согласованным условиям между сторонами. Приложение не списывает и не удерживает деньги.").font(.caption)
                }
            }

            Section(isOwner || isAdmin ? "Закрытые предложения" : "Моё предложение") {
                if !ready && loading { ProgressView("Загрузка…") }
                if ready && bids.isEmpty && (isOwner || isAdmin) {
                    Text("Предложений пока нет. Подача машины не гарантирована.").foregroundStyle(.secondary)
                }
                if (isOwner || isAdmin) && comparableBids.count >= 2 {
                    Button("Сравнить предложения", systemImage: "rectangle.split.2x1") { comparingBids = true }
                        .font(.headline)
                        .tint(LogisticsTint.control(in: colorScheme))
                        .frame(minHeight: 44)
                        .accessibilityIdentifier("freight.compare")
                }
                ForEach(bids) { bid in bidRow(bid) }
                if bids.count == 200 {
                    Text("Показаны первые 200 предложений. Для полного списка обратитесь к оператору.").font(.caption)
                }

                if isDriver && request.biddingOpen && bids.allSatisfy({ $0.status == "withdrawn" }) {
                    if ready && !isDriverTruckVerified {
                        VStack(alignment: .leading, spacing: 10) {
                            Label("Машина не подтверждена", systemImage: "lock.shield.fill")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(.orange)

                            Text("Без подтверждения машины водитель не может брать заказы. Загрузите документы в разделе «Мой транспорт» и дождитесь подтверждения администратора.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)

                            Button {
                                showVehicleSheet = true
                            } label: {
                                Label("Мой транспорт", systemImage: "truck.box")
                                    .font(.subheadline.weight(.semibold))
                                    .frame(maxWidth: .infinity, minHeight: 42)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(LogisticsTint.primary)
                        }
                        .padding(.vertical, 6)
                    } else {
                        Button {
                            showBid = true
                        } label: {
                            Label("Предложить цену рейса", systemImage: "checkmark.seal")
                                .font(.headline)
                        }
                        .disabled(!ready || loading || !isDriverTruckVerified)
                    }
                }
            }

            if isMember {
                Section("Действия по рейсу") {
                    if isCarrier && request.status == .awaitingConfirmation && !request.awaitingExpired {
                        Button("Подтвердить машину и полную цену") { Task { await perform { try await service.confirm(request.id) } } }
                    }
                    if isCarrier, let next = request.status.driverNext { Button(next.title) { action = next } }
                    if isOwner && request.status == .documentsReady { Button("Подтвердить документы и завершить рейс") { action = .closed } }
                    if request.status.canCancel { Button("Отменить / отказаться от рейса", role: .destructive) { action = .cancelled } }
                    if ![.published, .cancelled, .closed, .dispute].contains(request.status) { Button("Открыть инцидент / спор") { action = .dispute } }
                    if isAdmin && request.status == .dispute, let previous = request.previous_status {
                        Button("Разрешить инцидент → \(previous.title)") { action = previous }
                    }
                    Text("При споре зафиксируйте обстоятельства здесь и свяжитесь с другой стороной. Оператор рассматривает инцидент в административном кабинете; автоматическая компенсация не обещается.").font(.caption).foregroundStyle(.secondary)
                }.disabled(loading || !ready)

                Section("История · последние 100 событий") {
                    ForEach(events) { event in
                        VStack(alignment: .leading, spacing: 5) {
                            Text(event.status.title).font(.headline)
                            Text(event.note)
                            Text(event.created_at.formattedShortDateTime()).font(.caption).foregroundStyle(.secondary)
                            if let path = event.evidence_path {
                                Button("Открыть подтверждение") { Task { await openEvidence(path) } }
                            }
                        }
                    }
                    if ready && events.isEmpty { Text("Событий пока нет.") }
                }
            }

            if request.status == .closed && isMember {
                Section("Отзыв о рейсе") {
                    if let review { Text("Оценка: \(review.rating)/5"); Text(review.comment) }
                    else if isOwner {
                        Stepper("Оценка: \(rating)/5", value: $rating, in: 1...5)
                        TextField("Комментарий", text: $reviewComment, axis: .vertical)
                        Button("Оставить отзыв") { Task { await perform { try await service.review(request.id, rating: rating, comment: reviewComment) } } }.disabled(loading || reviewComment.count > 2000 || !ready)
                    }
                }
            }
        }
        .navigationTitle(request.displayTrackNumber)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button { Task { await refresh() } } label: { Image(systemName: "arrow.clockwise") }
                .disabled(loading)
                .accessibilityLabel("Обновить заявку")
        }
        .refreshable { await refresh() }
        .task { await refresh() }
        .sheet(isPresented: $showBid, onDismiss: { Task { await refresh() } }) { FreightBidForm(request: request) }
        .sheet(isPresented: $showVehicleSheet, onDismiss: { Task { await refresh() } }) { VehicleInfoView() }
        .sheet(item: $checkingOpening) { bid in
            FreightOpeningView(vehicle: bid.vehicle_snapshot, items: request.items)
        }
        .sheet(isPresented: $comparingBids) {
            FreightBidComparisonView(bids: comparableBids, items: request.items)
        }
        .sheet(item: $action, onDismiss: { Task { await refresh() } }) { target in FreightActionForm(request: request, target: target) }
        .confirmationDialog("Выбрать это предложение?", isPresented: Binding(get: { choosing != nil }, set: { if !$0 { choosing = nil } }), titleVisibility: .visible) {
            if let bid = choosing {
                Button("Выбрать за \(FreightMoney.format(bid.amount))") {
                    choosing = nil
                    Task { await perform { try await service.choose(request: request, bid: bid) } }
                }
            }
            Button("Назад", role: .cancel) { choosing = nil }
        } message: { Text("Проверьте машину и все условия. Перевозчик должен подтвердить выбранный рейс. Сервисный сбор пилота — 0 ₸.") }
        .alert("Действие не подтверждено", isPresented: Binding(get: { service.error != nil }, set: { if !$0 { service.error = nil } })) {
            Button("Понятно") { service.error = nil }
        } message: { Text(service.error ?? "") }
    }

    @ViewBuilder private func bidRow(_ bid: FreightBid) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(FreightMoney.format(bid.amount)).font(.title3.bold())
            Text(bid.terms)
            Text("\(bid.vehicle_snapshot.plate) · \(bid.vehicle_snapshot.payload_kg, specifier: "%.0f") кг · \(bid.vehicle_snapshot.length_m, specifier: "%.1f") × \(bid.vehicle_snapshot.width_m, specifier: "%.1f") × \(bid.vehicle_snapshot.height_m, specifier: "%.1f") м")
            if bid.vehicle_snapshot.body != .flatbed {
                LabeledContent("Проём", value: "\(bid.vehicle_snapshot.door_width_m) × \(bid.vehicle_snapshot.door_height_m) м")
                Button {
                    checkingOpening = bid
                } label: {
                    Label("Проверить погрузочный проём", systemImage: "ruler")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .padding(.horizontal, 10)
                        .background(LogisticsTint.primary.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
                }
                .buttonStyle(.borderless)
                .tint(LogisticsTint.control(in: colorScheme))
                .accessibilityIdentifier("freight.opening.\(bid.id)")
            }
            Text(bidLabel(bid.status)).font(.caption).foregroundStyle(.secondary)
            if isOwner && request.biddingOpen && bid.canSelect {
                Button("Сравнить условия и выбрать") { choosing = bid }.disabled(loading || !ready)
            }
            if auth.currentUser?.id.lowercased() == bid.carrier_id.lowercased() && request.status == .published && bid.status == "submitted" {
                Button("Отозвать предложение", role: .destructive) { Task { await perform { try await service.withdraw(bid.id) } } }.disabled(loading)
            }
        }.padding(.vertical, 5)
    }

    private func bidLabel(_ value: String) -> String {
        switch value {
        case "submitted": InterfaceText.value("Предложено")
        case "selected": InterfaceText.value("Выбрано заказчиком")
        case "confirmed": InterfaceText.value("Подтверждено перевозчиком")
        case "withdrawn": InterfaceText.value("Отозвано")
        default: InterfaceText.value("Не выбрано")
        }
    }

    private func refresh() async {
        guard !loading else { return }
        loading = true
        defer { loading = false }
        await read()
    }

    private func read() async {
        do {
            request = try await service.request(request.id)
            bids = try await service.bids(request.id)
            if let selected = request.selected_bid_id, !bids.contains(where: { $0.id == selected }) {
                bids.append(try await service.selectedBid(selected))
            }
            if isDriver, let user = auth.currentUser {
                driverVehicle = try? await service.vehicle(user.id)
            }
            if isMember {
                privateDetails = try await service.details(request.id)
                events = try await service.events(request.id)
                review = try await service.reviews(request.id).first
            } else {
                privateDetails = nil; events = []; review = nil
            }
            ready = true
        } catch {
            ready = false
            service.report(error, action: "load_request_detail")
        }
    }

    private func perform(_ operation: () async throws -> Void) async {
        guard !loading else { return }
        loading = true
        defer { loading = false }
        do { try await operation(); await read() }
        catch { service.report(error, action: "request_action") }
    }

    private func openEvidence(_ path: String) async {
        do { let url = try await service.evidenceURL(path); openURL(url) }
        catch { service.report(error, action: "open_evidence") }
    }
}

private struct FreightBidComparisonView: View {
    let bids: [FreightBid]
    let items: [CargoPlace]
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @State private var firstID: String
    @State private var secondID: String
    @State private var checkingOpening: FreightBid?

    init(bids: [FreightBid], items: [CargoPlace]) {
        self.bids = bids
        self.items = items
        _firstID = State(initialValue: bids.first?.id ?? "")
        _secondID = State(initialValue: bids.dropFirst().first?.id ?? "")
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if let first = bids.first(where: { $0.id == firstID }),
                       let second = bids.first(where: { $0.id == secondID }) {
                        ViewThatFits(in: .horizontal) {
                            HStack(alignment: .top, spacing: 12) {
                                card(first, selection: $firstID, excluding: secondID, title: "Первое предложение")
                                card(second, selection: $secondID, excluding: firstID, title: "Второе предложение")
                            }
                            VStack(spacing: 12) {
                                card(first, selection: $firstID, excluding: secondID, title: "Первое предложение")
                                card(second, selection: $secondID, excluding: firstID, title: "Второе предложение")
                            }
                        }
                    }
                }
                .padding(16)
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("Сравнение предложений")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Закрыть") { dismiss() } } }
            .sheet(item: $checkingOpening) { bid in
                FreightOpeningView(vehicle: bid.vehicle_snapshot, items: items)
            }
        }
    }

    private func card(_ bid: FreightBid, selection: Binding<String>, excluding: String, title: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            if bids.count > 2 {
                Picker(selection: selection) {
                    ForEach(bids.filter { $0.id != excluding }) { item in
                        Text(item.vehicle_snapshot.plate).tag(item.id)
                    }
                } label: { Text(title) }
                .labelsHidden()
                .tint(LogisticsTint.control(in: colorScheme))
                .padding(.leading, -8)
            } else {
                Text(bid.vehicle_snapshot.plate).font(.headline)
            }
            Text(FreightMoney.format(bid.amount)).font(.title3.bold().monospacedDigit())
            Text("\(bid.vehicle_snapshot.payload_kg, specifier: "%.0f") кг · \(bid.vehicle_snapshot.body.title)").font(.subheadline)
            Text("\(bid.vehicle_snapshot.length_m, specifier: "%.2f") × \(bid.vehicle_snapshot.width_m, specifier: "%.2f") × \(bid.vehicle_snapshot.height_m, specifier: "%.2f") м")
                .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
            Text(bid.terms).font(.subheadline)
            if bid.vehicle_snapshot.body != .flatbed {
                Button {
                    checkingOpening = bid
                } label: {
                    Label("Погрузочный проём", systemImage: "ruler")
                        .multilineTextAlignment(.leading)
                        .font(.subheadline.weight(.semibold))
                        .frame(minHeight: 44)
                }
                .tint(LogisticsTint.control(in: colorScheme))
                .accessibilityIdentifier("freight.compare.opening.\(bid.id)")
            }
        }
        .frame(minWidth: 134, maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
    }
}

extension FreightPhase: Identifiable { var id: String { rawValue } }

struct FreightBidForm: View {
    @EnvironmentObject private var auth: AuthService
    @Environment(\.dismiss) private var dismiss
    @StateObject private var service = FreightService()
    let request: FreightRequest
    @State private var amount = 100000
    @State private var terms = ""
    @State private var layout = false
    @State private var allCosts = false
    @State private var vehicle: FreightVehicle?
    @State private var busy = false
    @State private var operation = UUID()
    @State private var frozen = false

    private var automaticValidUntil: Date {
        let fallback = Date().addingTimeInterval(7 * 86400)
        if request.pickup_at > Date().addingTimeInterval(600) {
            return min(fallback, request.pickup_at)
        }
        return fallback
    }

    var body: some View {
        NavigationStack {
            Form {
                InterfaceLanguagePicker()
                Section(request.route) {
                    TextField("Полная цена рейса, ₸", value: $amount, format: .number)
                        .keyboardType(.numberPad)
                    TextField("Налоги, подача, погрузка, оплата, простой и исключения", text: $terms, axis: .vertical)
                    Toggle("Включены все обязательные расходы и применимые налоги", isOn: $allCosts)
                }.disabled(frozen)
                Section("Пригодность машины") {
                    if let vehicle {
                        Text("\(vehicle.plate) · \(vehicle.payload_kg, specifier: "%.0f") кг")
                        Text(vehicle.matches(items: request.items, body: request.body, loading: request.loading) ? "Базовые ограничения подходят. Это ещё не проверка фактической укладки." : "Машина не проходит ограничения массы, габаритов или погрузки.")
                        Text(vehicle.verified == true ? "Параметры проверены администратором" : "Дождитесь проверки параметров администратором")
                    } else {
                        Text("Загрузите документы и дождитесь подтверждения машины.")
                    }
                    Toggle("Проверил укладку, крепление, осевые нагрузки и подъезд. Машина подходит", isOn: $layout)
                        .disabled(frozen)
                }
                Button(frozen ? "Проверить / повторить отправку" : "Отправить закрытое предложение") {
                    Task { await submit() }
                }
                .disabled(busy || !canSubmit)
                Text("Конкуренты не видят вашу ставку. Согласованная сумма полностью предназначена перевозчику; сервисный сбор пилота 0 ₸.")
                    .font(.footnote)
            }
            .disabled(busy)
            .navigationTitle("Предложение цены")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Закрыть") { dismiss() }.disabled(busy) } }
            .task {
                guard let user = auth.currentUser else { return }
                do { vehicle = try await service.vehicle(user.id) } catch { service.report(error, action: "bid_vehicle") }
            }
            .alert("Предложение не подтверждено", isPresented: Binding(get: { service.error != nil }, set: { if !$0 { service.error = nil } })) {
                Button("Понятно") { service.error = nil }
            } message: {
                Text(service.error ?? "")
            }
        }
    }

    private var canSubmit: Bool {
        frozen || (
            (1...100000000).contains(amount)
            && (10...2000).contains(terms.trimmingCharacters(in: .whitespacesAndNewlines).count)
            && layout && allCosts
            && vehicle?.verified == true
            && (vehicle?.matches(items: request.items, body: request.body, loading: request.loading) ?? false)
        )
    }

    private func submit() async {
        busy = true; frozen = true
        defer { busy = false }
        do {
            try await service.bid(
                id: operation,
                request: request.id,
                amount: amount,
                terms: terms,
                until: automaticValidUntil,
                layout: layout
            )
            dismiss()
        } catch {
            service.report(error, action: "submit_bid")
        }
    }
}

struct FreightActionForm: View {
    @EnvironmentObject private var auth: AuthService
    @Environment(\.dismiss) private var dismiss
    @StateObject private var service = FreightService()
    let request: FreightRequest
    let target: FreightPhase
    @State private var operation = UUID()
    @State private var note = ""
    @State private var data: Data?
    @State private var mime = "application/pdf"
    @State private var fileName = ""
    @State private var evidencePath: String?
    @State private var importer = false
    @State private var busy = false
    @State private var frozen = false

    var body: some View {
        NavigationStack {
            Form {
                InterfaceLanguagePicker()
                Section(target.title) {
                    TextField("Что произошло / реквизиты подтверждения", text: $note, axis: .vertical).disabled(frozen)
                    if target.needsEvidence && request.status != .dispute {
                        Button(fileName.isEmpty ? "Прикрепить подтверждение" : fileName) { importer = true }.disabled(frozen)
                        Text("Отдельный PDF, JPEG или PNG до 10 МБ для текущего этапа. Файл доступен только сторонам рейса и администратору.").font(.caption)
                    }
                    if target == .closed { Text("Подтверждаю получение груза и документов. Это не подтверждение оплаты и не электронная подпись.") }
                    if target == .cancelled { Text("Согласуйте подтверждённые расходы на подачу напрямую. После погрузки обычная отмена недоступна.") }
                    if frozen { Text("Если ответ потерян, повтор проверит ту же операцию. Не создавайте новую заявку вместо проверки результата.").font(.caption) }
                    Button(busy ? "Сохранение…" : "Подтвердить действие") { Task { await submit() } }
                        .disabled(busy || note.trimmingCharacters(in: .whitespacesAndNewlines).count < 3 || note.count > 2000 || (target.needsEvidence && request.status != .dispute && data == nil && evidencePath == nil))
                }
            }
            .navigationTitle(target.title)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Закрыть") { dismiss() }.disabled(busy) } }
            .fileImporter(isPresented: $importer, allowedContentTypes: [.pdf, .jpeg, .png]) { result in
                do {
                    let url = try result.get()
                    let scope = url.startAccessingSecurityScopedResource()
                    defer { if scope { url.stopAccessingSecurityScopedResource() } }
                    let values = try url.resourceValues(forKeys: [.fileSizeKey, .contentTypeKey])
                    guard let size = values.fileSize, size > 0, size <= 10485760 else { throw FreightFailure.invalidFile }
                    let content = try Data(contentsOf: url)
                    guard content.count <= 10485760 else { throw FreightFailure.invalidFile }
                    data = content; fileName = url.lastPathComponent
                    mime = values.contentType?.preferredMIMEType ?? "application/pdf"
                } catch { service.report(error, action: "choose_evidence") }
            }
            .alert("Действие не подтверждено", isPresented: Binding(get: { service.error != nil }, set: { if !$0 { service.error = nil } })) {
                Button("Понятно") { service.error = nil }
            } message: {
                Text(service.error ?? "")
            }
        }
    }

    private func submit() async {
        guard let userID = auth.currentUser?.id else { return }
        busy = true; frozen = true
        defer { busy = false }
        do {
            if evidencePath == nil, let data { evidencePath = try await service.uploadEvidence(request: request.id, userID: userID, data: data, mime: mime) }
            try await service.transition(operation: operation, request: request, target: target, note: note, evidence: evidencePath)
            dismiss()
        } catch { service.report(error, action: "transition") }
    }
}
