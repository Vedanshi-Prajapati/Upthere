import SwiftUI

extension SettingsView {
    // MARK: - 5. About

    var aboutSection: some View {
        VStack(alignment: .leading, spacing: AppTheme.spacingSmall) {
            sectionHeader("About")

            groupedCard {
                HStack(spacing: AppTheme.spacingMedium) {
                    Image("AppLogo")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 44, height: 44)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(Color.white.opacity(0.15), lineWidth: 0.8)
                        )
                        .shadow(color: .black.opacity(0.2), radius: 6, y: 2)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("UpThere")
                            .font(.headline)
                            .foregroundStyle(AppTheme.textPrimary)
                        Text("Version \(viewModel.appVersion)")
                            .font(.caption)
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                    Spacer()
                }

                insetDivider

                HStack(alignment: .center, spacing: AppTheme.cardInnerGap) {
                    iconBadge(icon: "cloud.sun.fill", color: Color(red: 50 / 255, green: 155 / 255, blue: 245 / 255))
                    Text("Weather data provider")
                        .font(.body)
                        .foregroundStyle(AppTheme.textPrimary)
                    Spacer(minLength: 8)
                    Text(viewModel.weatherDataProvider)
                        .font(.subheadline)
                        .foregroundStyle(AppTheme.textSecondary)
                        .multilineTextAlignment(.trailing)
                }
                .frame(minHeight: 36)

                divider

                AttributionView()
                    .padding(.vertical, 4)
            }
        }
    }

    // MARK: - Helper Views

    func sectionHeader(_ title: String) -> some View {
        Text(LocalizedStringKey(title))
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(AppTheme.textSecondary)
            .padding(.leading, AppTheme.spacingXXSmall)
            .shadow(color: .black.opacity(0.15), radius: 3, x: 0, y: 1)
            .accessibilityAddTraits(.isHeader)
    }

    func groupedCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        WeatherCard(padding: AppTheme.spacingCardPadding) {
            VStack(spacing: AppTheme.cardInnerGap) {
                content()
            }
        }
    }

    func settingsNavigationRow(icon: String, color: Color, title: LocalizedStringKey, value: String) -> some View {
        HStack(spacing: AppTheme.cardInnerGap) {
            iconBadge(icon: icon, color: color)
            Text(title)
                .font(.body)
                .foregroundStyle(AppTheme.textPrimary)
            Spacer()
            Text(value)
                .font(.subheadline)
                .foregroundStyle(AppTheme.textSecondary)
            chevron
        }
        .frame(minHeight: 36)
        .contentShape(Rectangle())
    }

    var divider: some View {
        Rectangle()
            .fill(AppTheme.separator)
            .frame(height: 0.8)
            .padding(.vertical, 2)
    }

    var insetDivider: some View {
        Rectangle()
            .fill(AppTheme.separator)
            .frame(height: 0.8)
            .padding(.leading, 40)
            .padding(.vertical, 2)
    }

    var chevron: some View {
        Image(systemName: "chevron.right")
            .font(.footnote.weight(.semibold))
            .foregroundStyle(AppTheme.textTertiary)
    }

    func iconBadge(icon: String, color: Color) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(color)
            Image(systemName: icon)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppTheme.textPrimary)
        }
        .frame(width: 28, height: 28)
    }
}

