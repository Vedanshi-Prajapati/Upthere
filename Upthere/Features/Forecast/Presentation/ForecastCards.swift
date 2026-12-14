import SwiftUI

// MARK: - Subviews

struct HourlyCard: View {
    let hourly: HourlyWeather

    var isCurrentHour: Bool = false
    var isSelected: Bool = false
    @Environment(\.weatherFormatter) private var weatherFormatter
    var isNow: Bool { isCurrentHour || hourly.time == "Now" }

    var body: some View {
        let highlighted = isSelected || (isNow && !isSelected)
        WeatherCard(
            cornerRadius: AppTheme.radiusCard,
            padding: EdgeInsets(top: 12, leading: 8, bottom: 12, trailing: 8),
            borderColor: isSelected
                ? AppTheme.accent.opacity(0.95)
                : (isNow ? Color.white.opacity(0.35) : AppTheme.cardBorderLight)
        ) {
            VStack(spacing: 8) {
                Text(hourly.time)
                    .font(isSelected || isNow ? AppFont.footnoteSemibold : AppFont.footnoteMedium)
                    .foregroundStyle(highlighted ? AppTheme.textPrimary : AppTheme.textSecondary)
                    .lineLimit(1)

                Image(systemName: hourly.symbolName)
                    .symbolRenderingMode(.multicolor)
                    .symbolVariant(.fill)
                    .foregroundStyle(AppTheme.textPrimary)
                    .font(.title3)
                    .frame(height: 24)

                Text(weatherFormatter.temp(hourly.temperature))
                    .font(AppFont.headline)
                    .monospacedDigit()
                    .foregroundStyle(AppTheme.textPrimary)

                Text(verbatim: hourly.precipitationProbability.formatted(.percent.precision(.fractionLength(0))))
                    .font(.caption2.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(hourly.precipitationProbability >= 0.3
                        ? AppTheme.rainBlueLight
                        : AppTheme.textTertiary)
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: AppTheme.radiusCard, style: .continuous)
                .fill(isSelected ? AppTheme.accent.opacity(0.16) : Color.clear)
                .allowsHitTesting(false)
        )
        .frame(width: 74)
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isSelected, .isButton] : .isButton)
        .accessibilityLabel(
            "\(hourly.time), \(weatherFormatter.temp(hourly.temperature)), "
                + "\(Int(round(hourly.precipitationProbability * 100)))% chance of rain"
        )
    }
}

struct DailyWeatherRow: View {
    let daily: DailyWeather
    let overallMin: Double
    let overallMax: Double
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.weatherFormatter) private var weatherFormatter

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Text(daily.dayName)
                            .font(AppFont.headline)
                            .foregroundStyle(AppTheme.textPrimary)
                        Text(daily.date)
                            .font(AppFont.footnote)
                            .foregroundStyle(AppTheme.textSecondary)
                        Spacer()
                        Image(systemName: daily.symbolName)
                            .symbolRenderingMode(.multicolor)
                            .symbolVariant(.fill)
                            .foregroundStyle(AppTheme.textPrimary)
                            .font(AppFont.title3)
                        if daily.precipitationProbability > 0 {
                            Text(verbatim: daily.precipitationProbability.formatted(.percent.precision(.fractionLength(0))))
                                .font(AppFont.caption2Semibold)
                                .foregroundStyle(AppTheme.rainBlueLight)
                        }
                    }

                    HStack(spacing: 8) {
                        Text(weatherFormatter.temp(daily.lowTemperature))
                            .font(AppFont.body)
                            .foregroundStyle(AppTheme.textSecondary)

                        tempBar

                        Text(weatherFormatter.temp(daily.highTemperature))
                            .font(AppFont.bodySemibold)
                            .foregroundStyle(AppTheme.textPrimary)
                    }
                }
            } else {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(daily.dayName)
                            .font(AppFont.headline)
                            .foregroundStyle(AppTheme.textPrimary)
                            .lineLimit(1)
                        Text(daily.date)
                            .font(AppFont.footnote)
                            .foregroundStyle(AppTheme.textSecondary)
                            .lineLimit(1)
                    }
                    .frame(width: 68, alignment: .leading)

                    HStack(spacing: 5) {
                        Image(systemName: daily.symbolName)
                            .symbolRenderingMode(.multicolor)
                            .symbolVariant(.fill)
                            .foregroundStyle(AppTheme.textPrimary)
                            .font(.body)
                            .frame(width: 24)
                        if daily.precipitationProbability >= 0.1 {
                            Text(verbatim: daily.precipitationProbability.formatted(.percent.precision(.fractionLength(0))))
                                .font(.caption2.weight(.semibold))
                                .monospacedDigit()
                                .foregroundStyle(AppTheme.rainBlueLight)
                        }
                    }
                    .frame(width: 56, alignment: .leading)

                    Text(weatherFormatter.temp(daily.lowTemperature))
                        .font(AppFont.body)
                        .monospacedDigit()
                        .foregroundStyle(AppTheme.textSecondary)
                        .frame(width: 38, alignment: .trailing)

                    tempBar

                    Text(weatherFormatter.temp(daily.highTemperature))
                        .font(AppFont.bodySemibold)
                        .monospacedDigit()
                        .foregroundStyle(AppTheme.textPrimary)
                        .frame(width: 38, alignment: .trailing)
                }
            }
        }
        .padding(.horizontal, AppTheme.spacingCardPadding)
        .padding(.vertical, 14)
        .accessibilityElement(children: .combine)
    }

    private var tempBar: some View {
        GeometryReader { geo in
            let totalRange = max(1.0, overallMax - overallMin)
            let startPos = max(0.0, min(1.0, (daily.lowTemperature - overallMin) / totalRange))
            let widthPercent = max(0.06, min(1.0, (daily.highTemperature - daily.lowTemperature) / totalRange))

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.white.opacity(0.14))

                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [AppTheme.rainBlueLight, Color(red: 1.0, green: 0.80, blue: 0.28)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: max(6, widthPercent * geo.size.width))
                    .offset(x: max(0, startPos * geo.size.width))
            }
        }
        .frame(height: 5)
    }
}

// MARK: - Previews

#if DEBUG
#Preview("Forecast") {
    let repo = MockWeatherRepository()
    let uc = GetWeatherUseCase(repository: repo)
    let vm = HomeViewModel(getWeatherUseCase: uc)
    return ForecastView(viewModel: vm)
}

#Preview("Forecast AX3") {
    let repo = MockWeatherRepository()
    let uc = GetWeatherUseCase(repository: repo)
    let vm = HomeViewModel(getWeatherUseCase: uc)
    return ForecastView(viewModel: vm)
        .dynamicTypeSize(.accessibility3)
}
#endif
