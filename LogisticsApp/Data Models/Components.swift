import SwiftUI

struct ActionButton: View {
    let title: LocalizedStringKey
    let subtitle: LocalizedStringKey?
    let icon: String
    let iconColors: [Color]
    let action: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    init(
        title: LocalizedStringKey,
        subtitle: LocalizedStringKey? = nil,
        icon: String,
        iconColors: [Color] = [LogisticsTint.primaryBright, LogisticsTint.primary],
        action: @escaping () -> Void = {}
    ) {
        self.title = title
        self.subtitle = subtitle
        self.icon = icon
        self.iconColors = iconColors
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                ZStack {
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: iconColors,
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 46, height: 46)
                        .shadow(color: (iconColors.last ?? LogisticsTint.primary).opacity(0.24), radius: 6, x: 0, y: 3)

                    Image(systemName: icon)
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(.white)
                }
                .padding(.bottom, 2)

                Text(title)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)

                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 96)
            .padding(.vertical, 12)
            .padding(.horizontal, 8)
            .background(
                LogisticsTint.card(in: colorScheme),
                in: RoundedRectangle(cornerRadius: 20, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(LogisticsTint.cardBorder(in: colorScheme), lineWidth: 1)
            }
            .shadow(color: .black.opacity(colorScheme == .dark ? 0 : 0.03), radius: 8, x: 0, y: 3)
        }
        .buttonStyle(.plain)
    }
}
