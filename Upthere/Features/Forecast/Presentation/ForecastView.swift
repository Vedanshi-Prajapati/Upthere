import SwiftUI

struct ForecastView: View {
    private let viewModel: HomeViewModel
    @State private var selectedTab: ForecastTab = .daily
    @State private var selectedHourIndex: Int = 0
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.weatherFormatter) private var weatherFormatter
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    enum ForecastTab {
        case hourly, daily
    }

    init(viewModel: HomeViewModel) {
        self.viewModel = viewModel
    }

    var body: some View {
        ZStack {
            WeatherBackgroundView(
                condition: viewModel.displayedWeather?.condition,
                symbolName: viewModel.displayedWeather?.weatherSymbolName,
                isPaused: true
            )

            if let weather = viewModel.displayedWeather {
                forecastContent(weather: weather)
            } else {
                switch viewModel.state {
                case .idle:
                    Color.clear.task { await viewModel.loadWeather() }
                case .loading:
                    ProgressView().tint(.white)
                case .error(let msg, _):
                    Text(msg).foregroundStyle(AppTheme.textSecondary)
                        .padding(.horizontal, 24)
                case .loaded:
                    ProgressView().tint(.white)
                }
            }
        }
    }

    private func forecastContent(weather: Weather) -> some View {
        VStack(spacing: AppTheme.spacingLarge) {
            header(weather: weather)
            picker

            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: AppTheme.sectionGap) {
                    if selectedTab == .daily {
                        dailyView(weather: weather)
                        PrecipitationSection(weather: weather, tab: .daily)
                            .padding(.horizontal, AppTheme.screenHorizontalMargin)
                    } else {
                        hourlyView(weather: weather)
                        PrecipitationSection(weather: weather, tab: .hourly)
                            .padding(.horizontal, AppTheme.screenHorizontalMargin)
                    }

                    AttributionView()
                        .padding(.top, AppTheme.spacingSmall)
                }
                .padding(.top, AppTheme.spacingXSmall)
            }
            .scrollEdgeEffectStyle(.soft, for: .top)
            .scrollEdgeEffectStyle(.soft, for: .bottom)
            .contentMargins(.bottom, AppTheme.tabBarClearance, for: .scrollContent)
        }
    }

    private func header(weather: Weather) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Forecast")
                .font(.largeTitle.weight(.bold))
                .foregroundStyle(AppTheme.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Text(weather.cityName)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(AppTheme.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, AppTheme.screenHorizontalMargin)
        .padding(.top, AppTheme.spacingSmall)
        .shadow(color: .black.opacity(0.18), radius: 6, x: 0, y: 2)
    }

    private var picker: some View {
        HStack(spacing: 4) {
            pickerButton(title: "Hourly", tab: .hourly)
            pickerButton(title: "Daily", tab: .daily)
        }
        .padding(4)
        .background(
            Capsule(style: .continuous)
                .fill(reduceTransparency ? AppTheme.cardSolid : AppTheme.cardGlassTint)
                .background(
                    Group {
                        if !reduceTransparency {
                            Capsule(style: .continuous).fill(AppTheme.cardGlass)
                        }
                    }
                )
                .overlay(
                    Capsule(style: .continuous)
                        .stroke(AppTheme.cardBorder, lineWidth: 0.8)
                )
        )
        .padding(.horizontal, AppTheme.screenHorizontalMargin)
    }

    private func pickerButton(title: String, tab: ForecastTab) -> some View {
        let isSelected = selectedTab == tab
        return Button {
            withAnimation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.78)) {
                selectedTab = tab
            }
        } label: {
            Text(LocalizedStringKey(title))
                .font(.subheadline.weight(isSelected ? .semibold : .medium))
                .foregroundStyle(isSelected ? AppTheme.textPrimary : AppTheme.textSecondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(
                    Group {
                        if isSelected {
                            Capsule(style: .continuous)
                                .fill(Color.white.opacity(0.22))
                                .overlay(
                                    Capsule(style: .continuous)
                                        .stroke(Color.white.opacity(0.28), lineWidth: 0.8)
                                )
                        } else {
                            Color.clear
                        }
                    }
                )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("forecast_\(title.lowercased())_button")
        .accessibilityLabel("\(title) forecast")
        .accessibilityAddTraits(isSelected ? [.isSelected, .isButton] : [.isButton])
    }

    private func dailyView(weather: Weather) -> some View {
        let lows = weather.dailyForecast.map(\.lowTemperature)
        let highs = weather.dailyForecast.map(\.highTemperature)
        let overallMin = lows.min() ?? 10.0
        let overallMax = highs.max() ?? 35.0

        return WeatherCard(padding: EdgeInsets(top: 8, leading: 0, bottom: 8, trailing: 0)) {
            VStack(spacing: 0) {
                ForEach(Array(weather.dailyForecast.enumerated()), id: \.offset) { index, daily in
                    DailyWeatherRow(
                        daily: daily,
                        overallMin: overallMin,
                        overallMax: overallMax
                    )
                    if index < weather.dailyForecast.count - 1 {
                        Rectangle()
                            .fill(Color.white.opacity(0.1))
                            .frame(height: 1)
                            .padding(.horizontal, 16)
                    }
                }
            }
        }
        .padding(.horizontal, 20)
    }

    private func hourlyView(weather: Weather) -> some View {
        VStack(alignment: .leading, spacing: AppTheme.sectionGap) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(Array(weather.hourlyForecast.enumerated()), id: \.element.id) { index, hourly in
                        HourlyCard(
                            hourly: hourly,
                            isCurrentHour: index == 0,
                            isSelected: selectedHourIndex == index
                        )
                        .onTapGesture {
                            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.18)) {
                                selectedHourIndex = index
                            }
                        }
                    }
                }
                .padding(.horizontal, AppTheme.screenHorizontalMargin)
                .padding(.vertical, 2)
            }

            let focusedHour = weather.hourlyForecast.indices.contains(selectedHourIndex)
                ? weather.hourlyForecast[selectedHourIndex]
                : nil

            hourlyConditionsGrid(weather: weather, focusedHour: focusedHour)
        }
    }

    private func hourlyConditionsGrid(weather: Weather, focusedHour: HourlyWeather?) -> some View {
        VStack(alignment: .leading, spacing: AppTheme.cardInnerGap) {
            HStack(alignment: .firstTextBaseline) {
                Text(selectedHourIndex == 0 ? "Now" : (focusedHour?.time ?? "Now"))
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Text(weather.condition)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(AppTheme.textSecondary)
            }
            .padding(.horizontal, AppTheme.screenHorizontalMargin)

            let displayTemp = selectedHourIndex == 0
                ? weather.temperature
                : (focusedHour?.temperature ?? weather.temperature)
            let currentT = weatherFormatter.temp(displayTemp)
            let feelsT = weatherFormatter.temp(weather.feelsLike)
            let hourPrecipChance = focusedHour.map { Int(round($0.precipitationProbability * 100)) } ?? weather.precipitationChance
            let currentPrecipAmount = focusedHour?.precipitationAmount ?? weather.hourlyForecast.first?.precipitationAmount ?? 0.0
            let precipVal = weatherFormatter.precipitation(currentPrecipAmount)

            let rows: [(String, String, String, String, String, String)] = [
                ("Temperature", currentT, "Feels like \(feelsT)",
                 "Precipitation", "\(hourPrecipChance)%", precipVal),
                ("Wind", weatherFormatter.wind(weather.windSpeed), weather.windDirection,
                 "UV Index", "\(weather.uvIndex)", weather.uvDescription),
                ("Humidity", "\(weather.humidity)%", "Dew point \(weatherFormatter.temp(weather.dewPoint))",
                 "Visibility", weatherFormatter.visibility(weather.visibility), weather.visibilityDescription),
            ]

            WeatherCard(padding: EdgeInsets()) {
                VStack(spacing: 0) {
                    ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                        if dynamicTypeSize.isAccessibilitySize {
                            VStack(alignment: .leading, spacing: 0) {
                                forecastMetricCell(title: row.0, value: row.1, subtitle: row.2)
                                Rectangle().fill(AppTheme.separator).frame(height: 0.8)
                                forecastMetricCell(title: row.3, value: row.4, subtitle: row.5)
                            }
                        } else {
                            HStack(alignment: .top, spacing: 0) {
                                forecastMetricCell(title: row.0, value: row.1, subtitle: row.2)
                                Rectangle().fill(AppTheme.separator).frame(width: 0.8)
                                forecastMetricCell(title: row.3, value: row.4, subtitle: row.5)
                            }
                        }
                        if index < rows.count - 1 {
                            Rectangle().fill(AppTheme.separator).frame(height: 0.8)
                        }
                    }
                }
            }
            .padding(.horizontal, AppTheme.screenHorizontalMargin)
        }
    }

    private func forecastMetricCell(title: String, value: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(LocalizedStringKey(title))
                .font(AppFont.captionMedium)
                .foregroundStyle(AppTheme.textSecondary)
            Text(value)
                .font(AppFont.title3)
                .foregroundStyle(AppTheme.textPrimary)
            Text(LocalizedStringKey(subtitle))
                .font(AppFont.caption)
                .foregroundStyle(AppTheme.textTertiary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 14)
        .padding(.horizontal, 16)
        .accessibilityElement(children: .combine)
    }
}
