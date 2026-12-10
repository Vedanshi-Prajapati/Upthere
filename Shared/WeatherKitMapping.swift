import Foundation
import CoreLocation
import WeatherKit
import WidgetKit
import os

// MARK: - Pure WeatherKit -> Domain Weather Mapper

public nonisolated enum WeatherKitMapper {
    public static func mapToDomain(
        weather: WeatherKit.Weather,
        cityName: String,
        locationSubtitle: String = "",
        coordinate: CLLocationCoordinate2D? = nil,
        locationStatus: LocationStatus = .live
    ) -> Weather {
        mapToDomain(
            current: weather.currentWeather,
            hourlyForecast: weather.hourlyForecast,
            dailyForecast: weather.dailyForecast,
            weatherAlerts: weather.weatherAlerts,
            cityName: cityName,
            locationSubtitle: locationSubtitle,
            coordinate: coordinate,
            locationStatus: locationStatus
        )
    }

    public static func mapToDomain(
        current: CurrentWeather,
        hourlyForecast: Forecast<HourWeather>,
        dailyForecast: Forecast<DayWeather>,
        weatherAlerts: [WeatherKit.WeatherAlert]?,
        cityName: String,
        locationSubtitle: String = "",
        coordinate: CLLocationCoordinate2D? = nil,
        locationStatus: LocationStatus = .live
    ) -> Weather {
        let rawTemp = current.temperature.converted(to: .celsius).value
        let currentTemp = (rawTemp.isNaN || rawTemp.isInfinite) ? 20.0 : rawTemp.rounded()
        let rawFeelsLike = current.apparentTemperature.converted(to: .celsius).value
        let feelsLikeTemp = (rawFeelsLike.isNaN || rawFeelsLike.isInfinite) ? currentTemp : rawFeelsLike.rounded()

        let todayDaily = dailyForecast.first
        let rawHigh = todayDaily?.highTemperature.converted(to: .celsius).value ?? currentTemp
        let rawLow = todayDaily?.lowTemperature.converted(to: .celsius).value ?? currentTemp

        let calendar = Calendar.current
        let now = Date()
        let mappedHourly = mapHourlyForecast(hourlyForecast, now: now)
        let mappedDaily = mapDailyForecast(dailyForecast, calendar: calendar)
        let safeSymbol = current.symbolName.isEmpty ? "cloud.sun.fill" : current.symbolName
        let conditionDesc = normalizedConditionDescription(current.condition.description, symbolName: safeSymbol)
        let summary = buildWeatherSummary(conditionDesc: conditionDesc, hourly: mappedHourly)
        let todayRainChance = max(0, min(100, Int(((todayDaily?.precipitationChance ?? 0) * 100).rounded())))

        return Weather(
            cityName: cityName,
            locationSubtitle: locationSubtitle,
            latitude: coordinate?.latitude,
            longitude: coordinate?.longitude,
            temperature: currentTemp,
            condition: conditionDesc,
            highTemperature: max(rawHigh.rounded(), rawLow.rounded()),
            lowTemperature: min(rawHigh.rounded(), rawLow.rounded()),
            feelsLike: feelsLikeTemp,
            weatherSymbolName: safeSymbol,
            description: summary.description,
            humidity: max(0, min(100, Int((current.humidity * 100).rounded()))),
            dewPoint: current.dewPoint.converted(to: .celsius).value.rounded(),
            windSpeed: max(0, current.wind.speed.converted(to: .kilometersPerHour).value.rounded()),
            windDirection: "From \(current.wind.compassDirection.description.lowercased())",
            precipitationChance: todayRainChance,
            uvIndex: max(0, current.uvIndex.value),
            uvDescription: current.uvIndex.category.description,
            visibility: max(0.0, current.visibility.converted(to: .kilometers).value.rounded()),
            visibilityDescription: visibilityDescription(
                km: max(0.0, current.visibility.converted(to: .kilometers).value.rounded()),
                conditionDescription: current.condition.description
            ),
            pressure: max(800.0, min(1100.0, current.pressure.converted(to: .hectopascals).value.rounded())),
            pressureTrend: pressureTrendLabel(current.pressureTrend),
            alert: mapAlert(weatherAlerts),
            hourlyForecast: mappedHourly,
            dailyForecast: mappedDaily,
            rainWindow: summary.rainWindow,
            warmingInsight: "",
            chanceOfRain: todayRainChance,
            sunrise: todayDaily?.sun.sunrise.map { $0.formatted(date: .omitted, time: .shortened) } ?? "6:00 AM",
            sunset: todayDaily?.sun.sunset.map { $0.formatted(date: .omitted, time: .shortened) } ?? "6:00 PM",
            fetchTimestamp: now,
            isCached: false,
            locationStatus: locationStatus
        )
    }

    private static func visibilityDescription(km visKm: Double, conditionDescription: String) -> String {
        let condLower = conditionDescription.lowercased()
        let isRainyCondition = condLower.contains("rain") || condLower.contains("drizzle") ||
            condLower.contains("shower") || condLower.contains("storm")
        if isRainyCondition {
            return "Reduced by precipitation"
        } else if visKm >= 10 {
            return "Good"
        } else if visKm >= 5 {
            return "Moderate"
        } else {
            return "Poor"
        }
    }

    private static func pressureTrendLabel(_ trend: WeatherKit.PressureTrend) -> String {
        switch trend {
        case .rising: return "Rising"
        case .falling: return "Falling"
        case .steady: return "Steady"
        @unknown default: return "Steady"
        }
    }

    private static func mapHourlyForecast(_ hourlyForecast: Forecast<HourWeather>, now: Date) -> [HourlyWeather] {
        let filteredHours = hourlyForecast.filter { $0.date >= now.addingTimeInterval(-1800) }
        return filteredHours.prefix(16).map { hour in
            let windSpeed = max(0.0, hour.wind.speed.converted(to: .kilometersPerHour).value.rounded())
            let windGust = max(windSpeed, hour.wind.gust?.converted(to: .kilometersPerHour).value.rounded() ?? windSpeed)
            return HourlyWeather(
                date: hour.date,
                temperature: hour.temperature.converted(to: .celsius).value.rounded(),
                feelsLike: hour.apparentTemperature.converted(to: .celsius).value.rounded(),
                precipitationChance: max(0.0, min(1.0, hour.precipitationChance)),
                precipitationAmount: max(0.0, hour.precipitationAmount.converted(to: .millimeters).value),
                windSpeed: windSpeed,
                windGust: windGust,
                uvIndex: max(0, hour.uvIndex.value),
                cloudCover: max(0.0, min(1.0, hour.cloudCover)),
                symbolName: hour.symbolName.isEmpty ? "cloud.sun.fill" : hour.symbolName,
                isDaylight: hour.isDaylight
            )
        }
    }

    private static func mapDailyForecast(_ dailyForecast: Forecast<DayWeather>, calendar: Calendar) -> [DailyWeather] {
        dailyForecast.prefix(10).map { day in
            let dayName = calendar.isDateInToday(day.date)
                ? "Today"
                : day.date.formatted(.dateTime.weekday(.abbreviated))
            let low = day.lowTemperature.converted(to: .celsius).value.rounded()
            let high = day.highTemperature.converted(to: .celsius).value.rounded()
            return DailyWeather(
                dayName: dayName,
                date: day.date.formatted(.dateTime.day().month(.abbreviated)),
                symbolName: day.symbolName.isEmpty ? "cloud.sun.fill" : day.symbolName,
                precipitationProbability: day.precipitationChance,
                lowTemperature: min(low, high),
                highTemperature: max(low, high)
            )
        }
    }

    private static func mapAlert(_ weatherAlerts: [WeatherKit.WeatherAlert]?) -> WeatherAlert? {
        guard let alert = weatherAlerts?.first, alert.metadata.expirationDate > Date() else {
            return nil
        }
        let untilStr = alert.metadata.expirationDate.formatted(date: .omitted, time: .shortened)
        return WeatherAlert(
            source: alert.source,
            title: alert.summary,
            validUntil: "Until \(untilStr)",
            details: alert.summary,
            severity: String(describing: alert.severity),
            expirationDate: alert.metadata.expirationDate
        )
    }

    private static func normalizedConditionDescription(_ rawDescription: String, symbolName: String) -> String {
        let raw = rawDescription.trimmingCharacters(in: .whitespacesAndNewlines)
        if raw.isEmpty { return "Partly Cloudy" }
        if raw.lowercased() == "mostly clear" && symbolName.contains("cloud") {
            return "Partly Cloudy"
        }
        return raw
    }

    private static func buildWeatherSummary(
        conditionDesc: String,
        hourly: [HourlyWeather]
    ) -> (description: String, rainWindow: RainWindow?) {
        let timeFmt: (Date) -> String = { $0.formatted(.dateTime.hour()) }
        var sentenceParts: [String] = []
        var computedRainWindow: RainWindow?

        if hourly.count >= 2, let first = hourly.first {
            for hour in hourly.dropFirst() {
                let diff = hour.cloudCover - first.cloudCover
                if diff >= 0.35 {
                    let changeTime = timeFmt(hour.date)
                    sentenceParts.append(String(localized: "Cloud cover increasing around \(changeTime)."))
                    break
                } else if diff <= -0.35 {
                    let changeTime = timeFmt(hour.date)
                    sentenceParts.append(String(localized: "Skies clearing around \(changeTime)."))
                    break
                }
            }
        }

        let rainyHours = hourly.filter { $0.precipitationChance >= 0.30 }
        if let firstRain = rainyHours.first,
           let maxRain = rainyHours.max(by: { $0.precipitationChance < $1.precipitationChance }) {
            let lastRain = rainyHours.last ?? firstRain
            let sTime = timeFmt(firstRain.date)
            let eTime = timeFmt(lastRain.date)
            let prob = Int((maxRain.precipitationChance * 100).rounded())
            if sTime == eTime {
                sentenceParts.append(String(localized: "Rain likely around \(sTime) (\(prob)% chance)."))
            } else {
                sentenceParts.append(String(localized: "Rain expected between \(sTime) and \(eTime) (\(prob)% chance)."))
            }
            computedRainWindow = RainWindow(
                title: String(localized: "Rain likely around \(sTime)"),
                timeRange: "\(sTime) – \(eTime)",
                detail: String(localized: "\(prob)% chance of rain.")
            )
        }

        if let maxWind = hourly.max(by: { $0.windGust < $1.windGust }),
           maxWind.windGust >= 20 || maxWind.windSpeed >= 20 {
            let windTime = timeFmt(maxWind.date)
            let gustVal = Int(maxWind.windGust.rounded())
            sentenceParts.append(String(localized: "Wind gusts up to \(gustVal) km/h around \(windTime)."))
        } else if let firstWind = hourly.first, firstWind.windSpeed > 0 {
            let speedVal = Int(firstWind.windSpeed.rounded())
            sentenceParts.append(String(localized: "Gentle winds around \(speedVal) km/h."))
        }

        let desc = sentenceParts.isEmpty
            ? String(localized: "\(conditionDesc) conditions throughout the day.")
            : sentenceParts.joined(separator: " ")
        return (desc, computedRainWindow)
    }
}

// MARK: - Widget Weather Fetching Protocol & Live Implementation

public nonisolated protocol WidgetWeatherFetching: Sendable {
    func fetchWeather(for location: CLLocation, cityName: String) async throws -> Weather
}

public nonisolated final class LiveWidgetWeatherFetcher: WidgetWeatherFetching {
    private let weatherService: WeatherService

    public init(weatherService: WeatherService? = nil) {
        self.weatherService = weatherService ?? .shared
    }

    public func fetchWeather(for location: CLLocation, cityName: String) async throws -> Weather {
        try await withThrowingTaskGroup(of: Weather.self) { group in
            group.addTask { [weatherService] in
                let (current, hourly, daily, alerts) = try await weatherService.weather(
                    for: location,
                    including: .current, .hourly, .daily, .alerts
                )
                return WeatherKitMapper.mapToDomain(
                    current: current,
                    hourlyForecast: hourly,
                    dailyForecast: daily,
                    weatherAlerts: alerts,
                    cityName: cityName,
                    locationSubtitle: "",
                    coordinate: location.coordinate
                )
            }
            group.addTask {
                try await Task.sleep(for: .seconds(15))
                throw URLError(.timedOut)
            }
            guard let first = try await group.next() else {
                throw URLError(.unknown)
            }
            group.cancelAll()
            return first
        }
    }
}

// MARK: - Weather Widget Timeline Provider

public struct WeatherWidgetTimelineProvider: TimelineProvider {
    public let weatherFetcher: WidgetWeatherFetching
    public let snapshotStore: WidgetSnapshotStore

    public init(
        weatherFetcher: WidgetWeatherFetching = LiveWidgetWeatherFetcher(),
        snapshotStore: WidgetSnapshotStore = .shared
    ) {
        self.weatherFetcher = weatherFetcher
        self.snapshotStore = snapshotStore
    }

    public func placeholder(in context: Context) -> WeatherWidgetEntry {
        .preview
    }

    public func getSnapshot(in context: Context, completion: @escaping (WeatherWidgetEntry) -> Void) {
        if context.isPreview {
            completion(.preview)
        } else {
            let snapshot = snapshotStore.load()
            completion(WeatherWidgetEntry(from: snapshot))
        }
    }

    public func getTimeline(in context: Context, completion: @escaping (Timeline<WeatherWidgetEntry>) -> Void) {
        Task {
            let timeline = await loadTimeline()
            completion(timeline)
        }
    }

    public func loadTimeline() async -> Timeline<WeatherWidgetEntry> {
        let nextUpdate = Calendar.current.date(byAdding: .minute, value: 30, to: Date()) ?? Date().addingTimeInterval(30 * 60)
        guard let savedSnapshot = snapshotStore.load() else {
            // If no snapshot exists (the app was never opened), show "Open UpThere to set your location" state
            let emptyEntry = WeatherWidgetEntry.empty
            return Timeline(entries: [emptyEntry], policy: .after(nextUpdate))
        }

        guard let lat = savedSnapshot.latitude, let lon = savedSnapshot.longitude else {
            let fallbackEntry = WeatherWidgetEntry(from: savedSnapshot, isStale: false)
            return Timeline(entries: [fallbackEntry], policy: .after(nextUpdate))
        }

        let location = CLLocation(latitude: lat, longitude: lon)
        do {
            let weather = try await weatherFetcher.fetchWeather(for: location, cityName: savedSnapshot.city)
            let newSnapshot = WidgetSnapshot(from: weather)
            do {
                try snapshotStore.save(newSnapshot)
            } catch {
                let logger = Logger(subsystem: "com.vedanshi.upthereapp", category: "WeatherWidgetTimeline")
                logger.error("Failed to save widget snapshot: \(error.localizedDescription)")
            }

            let entries = makeHourlyEntries(from: newSnapshot)
            return Timeline(entries: entries, policy: .after(nextUpdate))
        } catch {
            let logger = Logger(subsystem: "com.vedanshi.upthereapp", category: "WeatherWidgetTimeline")
            logger.error("Failed to fetch weather for widget timeline: \(error.localizedDescription)")
            // If the fetch fails, fall back to the saved snapshot and show "Updated h:mm a"
            let fallbackEntry = WeatherWidgetEntry(from: savedSnapshot, isStale: true)
            return Timeline(entries: [fallbackEntry], policy: .after(nextUpdate))
        }
    }

    public func makeHourlyEntries(from snapshot: WidgetSnapshot) -> [WeatherWidgetEntry] {
        let now = Date()
        var entries: [WeatherWidgetEntry] = [
            WeatherWidgetEntry(from: snapshot, date: now, isStale: false)
        ]

        let futureHours = snapshot.hourly.filter { item in
            if let d = item.date {
                return d > now
            }
            return false
        }

        for (index, hourItem) in futureHours.prefix(4).enumerated() {
            guard let entryDate = hourItem.date else { continue }
            let remainingHourly = Array(futureHours.dropFirst(index))
            let hourlyEntry = WeatherWidgetEntry(
                date: entryDate,
                cityName: snapshot.city,
                condition: snapshot.condition,
                temperature: hourItem.temp,
                feelsLike: hourItem.temp,
                high: snapshot.high,
                low: snapshot.low,
                rainChance: hourItem.rainProb,
                symbolName: hourItem.symbol,
                rainInsight: snapshot.rainInsight,
                hourly: remainingHourly,
                daily: snapshot.daily,
                isStale: false,
                isEmpty: false,
                updatedAtText: nil
            )
            entries.append(hourlyEntry)
        }

        return entries
    }
}

