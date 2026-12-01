import SwiftUI

struct FreightOpeningView: View {
    private enum DiagramMode {
        case threeD
        case elevation
    }

    let vehicle: FreightVehicle
    let items: [CargoPlace]
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("interfaceLanguage") private var language = "kk"
    @AppStorage("appTheme") private var appThemeRaw = AppTheme.system.rawValue
    @State private var selected: UUID?
    @State private var mode: DiagramMode = .threeD

    private var activeLocale: Locale {
        Locale(identifier: language == "ru" ? "ru_KZ" : "kk_KZ")
    }

    private var checkedItems: [CargoPlace] {
        items.filter { vehicle.openingCheck(for: $0) != nil }
    }

    private var item: CargoPlace? {
        checkedItems.first { $0.id == selected } ?? checkedItems.min {
            (vehicle.openingCheck(for: $0)?.margin ?? 0) < (vehicle.openingCheck(for: $1)?.margin ?? 0)
        }
    }

    private var check: FreightOpeningCheck? {
        item.flatMap { vehicle.openingCheck(for: $0) }
    }

    private var elevationLabel: LocalizedStringKey {
        switch vehicle.loading {
        case .rear: "Вид сзади"
        case .side: "Вид сбоку"
        case .top: "Вид сверху"
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                topNavigationRow

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        Text("Проверка погрузочного проёма")
                            .font(.system(size: 30, weight: .bold))
                            .tracking(-0.4)
                            .lineSpacing(2)
                            .accessibilityAddTraits(.isHeader)

                        if let check, let item {
                            if checkedItems.count > 1 {
                                cargoPlaceSelector(current: item)
                            }

                            modeSelectorPills

                            Group {
                                switch mode {
                                case .threeD:
                                    threeDDiagram(check)
                                case .elevation:
                                    rearDiagram(check)
                                }
                            }

                            ViewThatFits(in: .horizontal) {
                                HStack(alignment: .top, spacing: 36) {
                                    dimensions(check)
                                }
                                VStack(alignment: .leading, spacing: 12) {
                                    dimensions(check)
                                }
                            }
                            .padding(.top, 2)

                            resultBanner(check)

                            Text("Схема предварительно оценивает ширину. Возможность погрузки подтверждает перевозчик.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        } else {
                            ContentUnavailableView("Нет размеров для проверки", systemImage: "ruler")
                                .padding(.vertical, 36)
                        }
                    }
                    .frame(maxWidth: 510, alignment: .leading)
                    .padding(.horizontal, 20)
                    .padding(.top, 10)
                    .padding(.bottom, 24)
                    .frame(maxWidth: .infinity)
                }
                .scrollIndicators(.hidden)
            }
            .background(LogisticsTint.canvas(in: colorScheme).ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .safeAreaInset(edge: .bottom) {
                bottomReturnBar
            }
        }
        .environment(\.locale, Locale(identifier: language))
    }

    // MARK: - Top Custom Header (Figma 1:1)

    private var topNavigationRow: some View {
        HStack(spacing: 10) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "arrow.left")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.primary)
                    .frame(width: 38, height: 38)
                    .background(LogisticsTint.card(in: colorScheme), in: Circle())
                    .overlay {
                        Circle().strokeBorder(LogisticsTint.cardBorder(in: colorScheme), lineWidth: 1)
                    }
                    .frame(minWidth: 44, minHeight: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Назад"))

            Text("Погрузочный проём")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)
                .lineLimit(1)

            Spacer(minLength: 8)

            Button {
                language = (language == "ru") ? "kk" : "ru"
            } label: {
                Text(verbatim: language == "ru" ? "RU / KK" : "KK / RU")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 12)
                    .frame(height: 36)
                    .background(
                        LogisticsTint.card(in: colorScheme),
                        in: RoundedRectangle(cornerRadius: 11, style: .continuous)
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .strokeBorder(LogisticsTint.cardBorder(in: colorScheme), lineWidth: 1)
                    }
                    .frame(minHeight: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Қазақша / Русский"))

            Button {
                appThemeRaw = (colorScheme == .dark ? AppTheme.light : AppTheme.dark).rawValue
            } label: {
                Image(systemName: colorScheme == .dark ? "sun.max" : "moon")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.primary)
                    .frame(width: 38, height: 38)
                    .background(LogisticsTint.card(in: colorScheme), in: Circle())
                    .overlay {
                        Circle().strokeBorder(LogisticsTint.cardBorder(in: colorScheme), lineWidth: 1)
                    }
                    .frame(minWidth: 44, minHeight: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Тақырып"))
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 4)
    }

    // MARK: - Cargo Place Selector (when > 1 item)

    private func cargoPlaceSelector(current: CargoPlace) -> some View {
        Menu {
            Picker("Грузовое место", selection: Binding(
                get: { current.id },
                set: { selected = $0 }
            )) {
                ForEach(Array(checkedItems.enumerated()), id: \.element.id) { index, place in
                    Text("\(index + 1). \(place.name)").tag(place.id)
                }
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "shippingbox")
                    .font(.caption.weight(.semibold))
                Text(current.name)
                    .font(.caption.weight(.bold))
                Image(systemName: "chevron.down")
                    .font(.caption2.weight(.bold))
            }
            .foregroundStyle(LogisticsTint.control(in: colorScheme))
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(LogisticsTint.card(in: colorScheme), in: Capsule())
            .overlay {
                Capsule().strokeBorder(LogisticsTint.cardBorder(in: colorScheme), lineWidth: 1)
            }
        }
    }

    // MARK: - 3D / Rear View Pills

    private var modeSelectorPills: some View {
        HStack(spacing: 10) {
            modePill(title: "Ракурс 3D", target: .threeD)
            modePill(title: elevationLabel, target: .elevation)
            Spacer(minLength: 0)
        }
    }

    private func modePill(title: LocalizedStringKey, target: DiagramMode) -> some View {
        let active = mode == target
        return Button {
            withAnimation(.snappy(duration: 0.2)) {
                mode = target
            }
        } label: {
            Text(title)
                .font(.footnote.weight(active ? .bold : .semibold))
                .foregroundStyle(active ? .white : .primary)
                .padding(.horizontal, 20)
                .frame(minWidth: 118, minHeight: 40)
                .background(
                    active ? LogisticsTint.primary : LogisticsTint.card(in: colorScheme),
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                )
                .overlay {
                    if !active {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(LogisticsTint.cardBorder(in: colorScheme), lineWidth: 1)
                    }
                }
        }
        .buttonStyle(.plain)
        .frame(minHeight: 44)
        .accessibilityAddTraits(active ? .isSelected : [])
    }

    // MARK: - 3D Isometric Diagram (Figma 03 · Clearance)

    private func threeDDiagram(_ check: FreightOpeningCheck) -> some View {
        let openingLabel = InterfaceText.value("ОЙЫҚ")
        let palletLabel = InterfaceText.value("ПАЛЕТА")
        let wireColor = colorScheme == .dark
            ? Color.white.opacity(0.55)
            : LogisticsTint.panel.opacity(0.62)
        let hiddenWireColor = colorScheme == .dark
            ? Color.white.opacity(0.26)
            : LogisticsTint.panel.opacity(0.32)
        let frameHighlight = check.fits
            ? LogisticsTint.control(in: colorScheme)
            : (colorScheme == .dark ? Color(red: 0.94, green: 0.48, blue: 0.34) : Color(red: 0.50, green: 0.20, blue: 0.13))

        return Canvas { ctx, size in
            let w = size.width
            let h = size.height

            // Front-right opening rectangle in isometric projection
            let openBL = CGPoint(x: w * 0.555, y: h * 0.725)
            let openBR = CGPoint(x: w * 0.765, y: h * 0.590)
            let openH = h * 0.345
            let openTL = CGPoint(x: openBL.x, y: openBL.y - openH)
            let openTR = CGPoint(x: openBR.x, y: openBR.y - openH)

            // Truck body depth receding up-left
            let depthDX = -w * 0.395
            let depthDY = -h * 0.175
            let backBL = CGPoint(x: openBL.x + depthDX, y: openBL.y + depthDY)
            let backBR = CGPoint(x: openBR.x + depthDX, y: openBR.y + depthDY)
            let backTL = CGPoint(x: openTL.x + depthDX, y: openTL.y + depthDY)
            let backTR = CGPoint(x: openTR.x + depthDX, y: openTR.y + depthDY)

            // Shaded truck floor
            var floor = Path()
            floor.move(to: backBL)
            floor.addLine(to: backBR)
            floor.addLine(to: openBR)
            floor.addLine(to: openBL)
            floor.closeSubpath()
            ctx.fill(floor, with: .color(LogisticsTint.primary.opacity(colorScheme == .dark ? 0.22 : 0.13)))

            // Subtle inner back edges
            var innerEdges = Path()
            innerEdges.move(to: backBL)
            innerEdges.addLine(to: backBR)
            innerEdges.move(to: backBR)
            innerEdges.addLine(to: backTR)
            innerEdges.move(to: backBR)
            innerEdges.addLine(to: openBR)
            ctx.stroke(innerEdges, with: .color(hiddenWireColor), lineWidth: 1.2)

            // Outer truck body wireframe edges
            var outerEdges = Path()
            outerEdges.move(to: backBL)
            outerEdges.addLine(to: backTL)
            outerEdges.addLine(to: backTR)
            outerEdges.addLine(to: openTR)
            outerEdges.move(to: backTL)
            outerEdges.addLine(to: openTL)
            outerEdges.move(to: backBL)
            outerEdges.addLine(to: openBL)
            ctx.stroke(outerEdges, with: .color(wireColor), style: StrokeStyle(lineWidth: 1.4, lineJoin: .round))

            // Highlighted opening frame ("ОЙЫҚ" / "ПРОЁМ")
            var openingPath = Path()
            openingPath.move(to: openBL)
            openingPath.addLine(to: openBR)
            openingPath.addLine(to: openTR)
            openingPath.addLine(to: openTL)
            openingPath.closeSubpath()
            ctx.stroke(openingPath, with: .color(frameHighlight), style: StrokeStyle(lineWidth: 2.4, lineJoin: .round))

            // Opening label inside upper half of the opening
            let openLabelPoint = CGPoint(
                x: (openTL.x + openTR.x) * 0.5 - w * 0.045,
                y: (openTL.y + openTR.y) * 0.5 + h * 0.015
            )
            ctx.draw(
                Text(verbatim: openingLabel)
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(wireColor),
                at: openLabelPoint
            )

            // Dashed threshold projection guide in front of opening
            var guide = Path()
            guide.move(to: CGPoint(x: openBL.x - w * 0.01, y: openBL.y + h * 0.012))
            guide.addLine(to: CGPoint(x: openBL.x + w * 0.068, y: openBL.y + h * 0.058))
            ctx.stroke(
                guide,
                with: .color(frameHighlight),
                style: StrokeStyle(lineWidth: 1.6, lineCap: .round, dash: [4, 3])
            )

            // 3D Isometric Pallet / Cargo Block positioned in front-right
            let widthScale = min(max(check.cargoWidth / max(check.openingWidth, 0.1), 0.72), 1.22)
            let heightScale = min(max(check.cargoHeight / max(check.openingHeight, 0.1), 0.50), 0.85)

            let halfSpanX = w * 0.095 * widthScale
            let halfSpanY = h * 0.056 * widthScale
            let boxHeight = h * 0.255 * heightScale

            let pBottom = CGPoint(x: w * 0.775, y: h * 0.835)
            let pLeft = CGPoint(x: pBottom.x - halfSpanX, y: pBottom.y - halfSpanY)
            let pRight = CGPoint(x: pBottom.x + halfSpanX * 0.92, y: pBottom.y - halfSpanY * 0.92)

            let pTopFront = CGPoint(x: pBottom.x, y: pBottom.y - boxHeight)
            let pTopLeft = CGPoint(x: pLeft.x, y: pLeft.y - boxHeight)
            let pTopRight = CGPoint(x: pRight.x, y: pRight.y - boxHeight)
            let pTopBack = CGPoint(
                x: pTopLeft.x + (pTopRight.x - pTopFront.x),
                y: pTopLeft.y + (pTopRight.y - pTopFront.y)
            )

            let topColor: Color
            let leftFaceColor: Color
            let rightFaceColor: Color

            if check.fits {
                topColor = Color(red: 0.45, green: 0.77, blue: 0.76)
                leftFaceColor = Color(red: 0.15, green: 0.54, blue: 0.55)
                rightFaceColor = LogisticsTint.primary
            } else {
                topColor = Color(red: 0.91, green: 0.68, blue: 0.52)
                leftFaceColor = Color(red: 0.83, green: 0.54, blue: 0.37)
                rightFaceColor = Color(red: 0.68, green: 0.37, blue: 0.23)
            }

            var topFace = Path()
            topFace.move(to: pTopFront)
            topFace.addLine(to: pTopLeft)
            topFace.addLine(to: pTopBack)
            topFace.addLine(to: pTopRight)
            topFace.closeSubpath()
            ctx.fill(topFace, with: .color(topColor))

            var leftFace = Path()
            leftFace.move(to: pBottom)
            leftFace.addLine(to: pLeft)
            leftFace.addLine(to: pTopLeft)
            leftFace.addLine(to: pTopFront)
            leftFace.closeSubpath()
            ctx.fill(leftFace, with: .color(leftFaceColor))

            var rightFace = Path()
            rightFace.move(to: pBottom)
            rightFace.addLine(to: pTopFront)
            rightFace.addLine(to: pTopRight)
            rightFace.addLine(to: pRight)
            rightFace.closeSubpath()
            ctx.fill(rightFace, with: .color(rightFaceColor))

            // Pallet label below cube
            ctx.draw(
                Text(verbatim: palletLabel)
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(wireColor),
                at: CGPoint(x: pBottom.x - w * 0.015, y: min(h * 0.905, pBottom.y + 13))
            )
        }
        .frame(height: 256)
        .background(
            LogisticsTint.primary.opacity(colorScheme == .dark ? 0.16 : 0.11),
            in: RoundedRectangle(cornerRadius: 18, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(LogisticsTint.primary.opacity(0.14), lineWidth: 1)
        }
        .accessibilityHidden(true)
    }

    // MARK: - Rear / Elevation 2D Diagram (Figma 03b · Rear view)

    private func rearDiagram(_ check: FreightOpeningCheck) -> some View {
        let doorStroke = colorScheme == .dark
            ? Color.white.opacity(0.65)
            : LogisticsTint.panel.opacity(0.72)
        let cargoFill = check.fits
            ? LogisticsTint.primary.opacity(0.26)
            : Color(red: 0.94, green: 0.72, blue: 0.58)
        let cargoStroke = check.fits
            ? LogisticsTint.control(in: colorScheme)
            : (colorScheme == .dark ? Color(red: 0.96, green: 0.56, blue: 0.42) : Color(red: 0.50, green: 0.20, blue: 0.13))
        let tickStroke = check.fits
            ? LogisticsTint.control(in: colorScheme)
            : (colorScheme == .dark ? Color(red: 0.96, green: 0.54, blue: 0.40) : Color(red: 0.62, green: 0.22, blue: 0.15))

        return Canvas { ctx, size in
            let maxW = max(check.openingWidth, check.cargoWidth, 0.1)
            let maxH = max(check.openingHeight, check.cargoHeight, 0.1)
            let scale = min(size.width * 0.56 / maxW, size.height * 0.48 / maxH)
            let baseline = size.height * 0.70

            func rectangle(width: Double, height: Double) -> CGRect {
                let scaledWidth = width * scale
                let scaledHeight = height * scale
                return CGRect(
                    x: (size.width - scaledWidth) / 2,
                    y: baseline - scaledHeight,
                    width: scaledWidth,
                    height: scaledHeight
                )
            }

            let door = rectangle(width: check.openingWidth, height: check.openingHeight)
            let cargo = rectangle(width: check.cargoWidth, height: check.cargoHeight)

            // Opening frame
            ctx.fill(Path(door), with: .color(LogisticsTint.primary.opacity(0.05)))
            ctx.stroke(Path(door), with: .color(doorStroke), lineWidth: 1.7)

            // Cargo rounded box with inner dashed contour
            let cargoOuter = Path(roundedRect: cargo, cornerRadius: 7)
            ctx.fill(cargoOuter, with: .color(cargoFill))
            ctx.stroke(cargoOuter, with: .color(cargoStroke), lineWidth: 1.5)

            if cargo.width > 14 && cargo.height > 14 {
                let cargoInner = Path(roundedRect: cargo.insetBy(dx: 4, dy: 4), cornerRadius: 4)
                ctx.stroke(
                    cargoInner,
                    with: .color(cargoStroke.opacity(0.85)),
                    style: StrokeStyle(lineWidth: 1.2, dash: [4, 4])
                )
            }

            // Highlighted opening sill line
            var sill = Path()
            sill.move(to: CGPoint(x: min(door.minX, cargo.minX), y: baseline))
            sill.addLine(to: CGPoint(x: max(door.maxX, cargo.maxX), y: baseline))
            ctx.stroke(sill, with: .color(LogisticsTint.control(in: colorScheme)), lineWidth: 2)

            // Opening width label above top edge
            ctx.draw(
                Text("\(measurement(check.openingWidth)) м")
                    .font(.caption.weight(.semibold).monospacedDigit())
                    .foregroundStyle(doorStroke),
                at: CGPoint(x: door.midX, y: min(door.minY, cargo.minY) - 14)
            )

            // Dimension callout bar with end ticks below cargo
            let tickY = baseline + 15
            var dimBar = Path()
            dimBar.move(to: CGPoint(x: cargo.minX, y: tickY))
            dimBar.addLine(to: CGPoint(x: cargo.maxX, y: tickY))
            dimBar.move(to: CGPoint(x: cargo.minX, y: tickY - 4.5))
            dimBar.addLine(to: CGPoint(x: cargo.minX, y: tickY + 4.5))
            dimBar.move(to: CGPoint(x: cargo.maxX, y: tickY - 4.5))
            dimBar.addLine(to: CGPoint(x: cargo.maxX, y: tickY + 4.5))
            ctx.stroke(dimBar, with: .color(tickStroke), lineWidth: 1.5)

            ctx.draw(
                Text("\(measurement(check.cargoWidth)) м")
                    .font(.caption.weight(.semibold).monospacedDigit())
                    .foregroundStyle(doorStroke),
                at: CGPoint(x: cargo.midX, y: tickY + 15)
            )
        }
        .frame(height: 256)
        .background(
            LogisticsTint.primary.opacity(colorScheme == .dark ? 0.16 : 0.11),
            in: RoundedRectangle(cornerRadius: 18, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(LogisticsTint.primary.opacity(0.14), lineWidth: 1)
        }
        .accessibilityHidden(true)
    }

    // MARK: - Dimensions Readout

    private func measurement(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(2)).locale(activeLocale))
    }

    @ViewBuilder
    private func dimensions(_ check: FreightOpeningCheck) -> some View {
        if check.widthMargin >= 0 && check.heightMargin < 0 {
            singleDimension("Высота груза", check.cargoHeight)
            singleDimension("Высота проёма", check.openingHeight)
        } else {
            singleDimension("Ширина груза", check.cargoWidth)
            singleDimension("Ширина проёма", check.openingWidth)
        }
    }

    private func singleDimension(_ label: LocalizedStringKey, _ meters: Double) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
            Text("\(measurement(meters)) м")
                .font(.system(size: 28, weight: .bold).monospacedDigit())
                .tracking(-0.4)
                .fixedSize(horizontal: true, vertical: false)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - Alert / Result Banner

    private func resultBanner(_ check: FreightOpeningCheck) -> some View {
        let textTint: Color = check.fits
            ? LogisticsTint.control(in: colorScheme)
            : (colorScheme == .dark ? Color(red: 1.0, green: 0.74, blue: 0.62) : Color(red: 0.53, green: 0.16, blue: 0.09))
        let bgTint: Color = check.fits
            ? LogisticsTint.primary.opacity(colorScheme == .dark ? 0.18 : 0.12)
            : (colorScheme == .dark ? Color(red: 0.45, green: 0.16, blue: 0.10).opacity(0.45) : Color(red: 0.985, green: 0.895, blue: 0.845))

        return HStack(alignment: .top, spacing: 12) {
            Image(systemName: check.fits ? "checkmark.circle" : "exclamationmark.triangle")
                .font(.body.weight(.semibold))
                .foregroundStyle(textTint)
                .padding(.top, 2)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                Text(check.fits ? "Размеры проёма подходят" : "Груз не проходит")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(textTint)

                if check.widthMargin < 0 {
                    Text(verbatim: widthDeficitText(-check.widthMargin))
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(textTint.opacity(0.92))
                }
                if check.heightMargin < 0 {
                    Text("По второй стороне не хватает: \(measurement(-check.heightMargin)) м")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(textTint.opacity(0.92))
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(bgTint, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func widthDeficitText(_ deficitMeters: Double) -> String {
        if deficitMeters < 1.0 {
            let cm = max(1, Int((deficitMeters * 100).rounded()))
            return String(format: InterfaceText.value("Палета на %lld см шире проёма."), cm)
        }
        return String(format: InterfaceText.value("Ширины не хватает: %@ м"), measurement(deficitMeters))
    }

    // MARK: - Bottom CTA Bar (Left Label + Right Arrow, Figma 1:1)

    private var bottomReturnBar: some View {
        Button {
            dismiss()
        } label: {
            HStack {
                Text("К предложениям")
                    .font(.body.weight(.semibold))
                Spacer()
                Image(systemName: "arrow.right")
                    .font(.subheadline.weight(.bold))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 20)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(
                LogisticsTint.primary,
                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
            )
            .shadow(color: LogisticsTint.primary.opacity(colorScheme == .dark ? 0.35 : 0.24), radius: 10, x: 0, y: 5)
        }
        .buttonStyle(.plain)
        .frame(maxWidth: 510)
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity)
        .background(LogisticsTint.canvas(in: colorScheme).opacity(0.95))
    }
}
