import SwiftUI

extension WeatherScrollContent {

    // MARK: Alert
    func alertSection(_ alert: WeatherAlert) -> some View {
        Button {
            onNavigateToInsights?()
        } label: {
            WeatherCard(padding: AppTheme.spacingLarge, borderColor: AppTheme.alertAmber.opacity(0.6)) {
                HStack(alignment: .top, spacing: AppTheme.spacingMedium) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(AppTheme.alertAmber)
                        .font(.headline)
                        .padding(.top, 2)
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 4) {
                            if differentiateWithoutColor {
                                Text("[ALERT]")
                                    .font(AppFont.captionSemibold)
                                    .foregroundStyle(AppTheme.alertAmber)
                            }
                            Text("Official alert · \(alert.source)")
                                .font(.footnote)
                                .foregroundStyle(AppTheme.alertAmber)
                        }
                        Text(alert.title)
                            .font(.headline)
                            .foregroundStyle(AppTheme.textPrimary)
                            .accessibilityAddTraits(.isHeader)
                        Text(alert.validUntil)
                            .font(.footnote)
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .foregroundStyle(AppTheme.textTertiary)
                        .font(.subheadline.weight(.medium))
                        .padding(.top, 2)
                }
            }
        }
        .buttonStyle(.plain)
        .padding(.bottom, AppTheme.spacingXLarge)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("home_alert_button")
        .accessibilityLabel("Severe weather alert: \(alert.title). \(alert.validUntil)")
        .accessibilityHint("Opens severe weather alert details")
    }

    // MARK: Metrics Grid
    var metricsGrid: some View {
        let dew = weatherFormatter.temp(weather.dewPoint)
        let wind = weatherFormatter.wind(weather.windSpeed)
        let vis = weatherFormatter.visibility(weather.visibility)
        let press = weatherFormatter.pressure(weather.pressure)
        let nextHourChance = weather.hourlyForecast.first.map {
            max(0, min(100, Int(($0.precipitationProbability * 100).rounded())))
        } ?? weather.precipitationChance

        let rows: [(String, String, String, String, String, String)] = [
            ("Humidity", "\(weather.humidity)%", "Dew point \(dew)",
             "Wind", wind, weather.windDirection),
            ("Precipitation", "\(nextHourChance)%", "Next hour",
             "UV index", "\(weather.uvIndex)", weather.uvDescription),
            ("Visibility", vis, weather.visibilityDescription,
             "Pressure", press, weather.pressureTrend)
        ]

        return WeatherCard(padding: EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0)) {
            VStack(spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    if dynamicTypeSize.isAccessibilitySize {
                        VStack(alignment: .leading, spacing: 0) {
                            MetricCell(title: row.0, value: row.1, subtitle: row.2)
                            Rectangle().fill(AppTheme.cardBorderLight).frame(height: 1)
                            MetricCell(title: row.3, value: row.4, subtitle: row.5)
                        }
                    } else {
                        HStack(alignment: .top, spacing: 0) {
                            MetricCell(title: row.0, value: row.1, subtitle: row.2)
                            Rectangle()
                                .fill(AppTheme.cardBorderLight)
                                .frame(width: 1)
                            MetricCell(title: row.3, value: row.4, subtitle: row.5)
                        }
                    }
                    if rows.firstIndex(where: { $0.0 == row.0 }) != rows.count - 1 {
                        Rectangle()
                            .fill(AppTheme.cardBorderLight)
                            .frame(height: 1)
                    }
                }
            }
        }
        .padding(.bottom, AppTheme.spacingXLarge)
    }

    // MARK: UpThere Insight Section
    var insightSection: some View {
        Group {
            if let rain = effectiveInsights.rainInsight {
                VStack(alignment: .leading, spacing: AppTheme.spacingSmall) {
                    Button {
                        onNavigateToInsights?()
                    } label: {
                        VStack(alignment: .leading, spacing: AppTheme.spacingXSmall) {
                            HStack(spacing: AppTheme.spacingXSmall) {
                                Image(systemName: "sparkles")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(AppTheme.textSecondary)
                                Text("UpThere insight")
                                    .font(.footnote.weight(.medium))
                                    .foregroundStyle(AppTheme.textSecondary)
                                    .accessibilityAddTraits(.isHeader)
                            }
                            Text(LocalizedStringKey(rain.title))
                                .font(.headline)
                                .foregroundStyle(AppTheme.textPrimary)
                            Text(rain.timeRange)
                                .font(.title.weight(.light))
                                .foregroundStyle(AppTheme.textPrimary)
                                .tracking(-0.5)
                            Text(LocalizedStringKey(rain.detail))
                                .font(.footnote)
                                .foregroundStyle(AppTheme.textSecondary)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("home_insight_button")
                    .accessibilityLabel("UpThere insight: \(rain.title), \(rain.timeRange). \(rain.detail)")
                    .accessibilityHint("Opens Insights tab")

                    if rain.isRainWithinTwoHours {
                        TrackRainButton(
                            cityName: weather.cityName,
                            hourly: weather.hourlyForecast
                        )
                    }
                }
                .padding(.bottom, AppTheme.spacingLarge)
            } else if weather.precipitationChance < 10 {
                // Dry day — show a clear summary instead of empty grey dashes
                HStack(spacing: 10) {
                    Image(systemName: "checkmark.circle.fill")
                        .symbolRenderingMode(.multicolor)
                        .symbolVariant(.fill)
                        .foregroundStyle(AppTheme.textPrimary)
                        .font(.title3)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("No rain expected today")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(AppTheme.textPrimary)
                            .accessibilityAddTraits(.isHeader)
                        Text("Enjoy the dry weather.")
                            .font(.footnote)
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                }
                .padding(.bottom, AppTheme.spacingLarge)
                .accessibilityElement(children: .combine)
            }
        }
    }

    // MARK: Precipitation Bar Chart
    var precipitationChart: some View {
        Group {
            if !weather.hourlyForecast.isEmpty {
                let peakChance = Int(round((weather.hourlyForecast.map(\.precipitationProbability).max() ?? 0) * 100))
                WeatherCard(padding: AppTheme.spacingLarge) {
                    VStack(alignment: .leading, spacing: AppTheme.cardInnerGap) {
                        HStack(alignment: .center) {
                            Text("Precipitation probability")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(AppTheme.textPrimary)
                                .accessibilityAddTraits(.isHeader)
                            Spacer()
                            if effectiveInsights.hasPrecipitationInNext24Hours {
                                Text("Peak \(peakChance)%")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(AppTheme.rainBlueLight)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(
                                        Capsule()
                                            .fill(AppTheme.rainBlue.opacity(0.18))
                                    )
                            }
                        }

                        if !effectiveInsights.hasPrecipitationInNext24Hours {
                            HStack(spacing: AppTheme.spacingSmall) {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(AppTheme.accent)
                                Text("No rain expected in the next 24 hours")
                                    .font(.footnote)
                                    .foregroundStyle(AppTheme.textSecondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .frame(height: 44)
                        } else {
                            PrecipitationBarChart(hourly: weather.hourlyForecast)
                                .frame(height: 76)
                                .accessibilityIdentifier("home_precipitation_chart")
                        }
                    }
                }
                .padding(.bottom, AppTheme.spacingXLarge)
            }
        }
    }

    // MARK: Temperature Line Chart
    var temperatureChart: some View {
        Group {
            if !weather.hourlyForecast.isEmpty {
                WeatherCard(padding: AppTheme.spacingLarge) {
                    VStack(alignment: .leading, spacing: AppTheme.spacingMedium) {
                        VStack(alignment: .leading, spacing: AppTheme.spacingXXSmall) {
                            Text("How will temperature change?")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(AppTheme.textPrimary)
                                .accessibilityAddTraits(.isHeader)
                            Text("Drag across the chart to see each hour.")
                                .font(.footnote)
                                .foregroundStyle(AppTheme.textSecondary)
                        }

                        TemperatureLineChart(
                            hourly: weather.hourlyForecast,
                            currentTemperature: weather.temperature,
                            high: weather.highTemperature,
                            low: weather.lowTemperature
                        )
                        .accessibilityIdentifier("temperature_line_chart")

                        let warmingText = effectiveInsights.warmingSummary
                        if !warmingText.isEmpty {
                            Text(LocalizedStringKey(warmingText))
                                .font(.footnote)
                                .foregroundStyle(AppTheme.textSecondary)
                        }
                    }
                }
                .padding(.bottom, AppTheme.spacingXLarge)
            }
        }
    }

    // MARK: Today Section
    var todaySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Today")
                .font(AppFont.headline)
                .foregroundStyle(AppTheme.textPrimary)
                .accessibilityAddTraits(.isHeader)

            WeatherCard(padding: EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0)) {
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 0) {
                        TodayCell(label: "Chance of rain", value: "\(weather.chanceOfRain)%")
                        Rectangle().fill(AppTheme.cardBorderLight).frame(height: 1)
                        TodayCell(label: "Sunrise", value: weather.sunrise.isEmpty ? "6:00 AM" : weather.sunrise)
                        Rectangle().fill(AppTheme.cardBorderLight).frame(height: 1)
                        TodayCell(label: "Sunset", value: weather.sunset.isEmpty ? "6:00 PM" : weather.sunset)
                    }
                } else {
                    HStack(alignment: .top, spacing: 0) {
                        TodayCell(label: "Chance of rain", value: "\(weather.chanceOfRain)%")
                        Rectangle()
                            .fill(AppTheme.cardBorderLight)
                            .frame(width: 1)
                        TodayCell(label: "Sunrise", value: weather.sunrise.isEmpty ? "6:00 AM" : weather.sunrise)
                        Rectangle()
                            .fill(AppTheme.cardBorderLight)
                            .frame(width: 1)
                        TodayCell(label: "Sunset", value: weather.sunset.isEmpty ? "6:00 PM" : weather.sunset)
                    }
                }
            }
        }
    }
}

