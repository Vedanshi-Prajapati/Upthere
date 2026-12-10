import Foundation

// MARK: - Domain Weather Struct

public nonisolated struct Weather: Equatable, Sendable, Codable {
    public let cityName: String
    public let locationSubtitle: String
    public let latitude: Double?
    public let longitude: Double?
    public let temperature: Double
    public let condition: String
    public let highTemperature: Double
    public let lowTemperature: Double
    public let feelsLike: Double
    public let weatherSymbolName: String
    public let description: String
    public let humidity: Int
    public let dewPoint: Double
    public let windSpeed: Double
    public let windDirection: String
    public let precipitationChance: Int
    public let uvIndex: Int
    public let uvDescription: String
    public let visibility: Double
    public let visibilityDescription: String
    public let pressure: Double
    public let pressureTrend: String
    public let alert: WeatherAlert?
    public let hourlyForecast: [HourlyWeather]
    public let dailyForecast: [DailyWeather]
    public let rainWindow: RainWindow?
    public let warmingInsight: String
    public let chanceOfRain: Int
    public let sunrise: String
    public let sunset: String
    public let fetchTimestamp: Date
    public let isCached: Bool
    public let locationStatus: LocationStatus

    enum CodingKeys: String, CodingKey {
        case cityName, locationSubtitle, latitude, longitude
        case temperature, condition, highTemperature, lowTemperature, feelsLike
        case weatherSymbolName, description, humidity, dewPoint, windSpeed, windDirection
        case precipitationChance, uvIndex, uvDescription, visibility, visibilityDescription
        case pressure, pressureTrend, alert, hourlyForecast, dailyForecast, rainWindow
        case warmingInsight, chanceOfRain, sunrise, sunset, fetchTimestamp, isCached
        case locationStatus
    }

    public init(
        cityName: String,
        locationSubtitle: String = "",
        latitude: Double? = nil,
        longitude: Double? = nil,
        temperature: Double,
        condition: String,
        highTemperature: Double,
        lowTemperature: Double,
        feelsLike: Double = 0,
        weatherSymbolName: String = "cloud.sun.fill",
        description: String = "",
        humidity: Int = 0,
        dewPoint: Double = 0,
        windSpeed: Double = 0,
        windDirection: String = "",
        precipitationChance: Int = 0,
        uvIndex: Int = 0,
        uvDescription: String = "",
        visibility: Double = 0,
        visibilityDescription: String = "",
        pressure: Double = 0,
        pressureTrend: String = "",
        alert: WeatherAlert? = nil,
        hourlyForecast: [HourlyWeather] = [],
        dailyForecast: [DailyWeather] = [],
        rainWindow: RainWindow? = nil,
        warmingInsight: String = "",
        chanceOfRain: Int = 0,
        sunrise: String = "",
        sunset: String = "",
        fetchTimestamp: Date = Date(),
        isCached: Bool = false,
        locationStatus: LocationStatus = .live
    ) {
        self.cityName = cityName.trimmingCharacters(in: .whitespacesAndNewlines)
        self.locationSubtitle = locationSubtitle.trimmingCharacters(in: .whitespacesAndNewlines)
        self.latitude = latitude
        self.longitude = longitude

        let validTemp = (temperature.isNaN || temperature.isInfinite) ? 20.0 : temperature
        self.temperature = validTemp
        self.feelsLike = (feelsLike.isNaN || feelsLike.isInfinite) ? validTemp : feelsLike

        let rawLow = (lowTemperature.isNaN || lowTemperature.isInfinite) ? validTemp : lowTemperature
        let rawHigh = (highTemperature.isNaN || highTemperature.isInfinite) ? validTemp : highTemperature
        self.lowTemperature = min(rawLow, rawHigh)
        self.highTemperature = max(rawLow, rawHigh)

        self.condition = condition.isEmpty ? "Partly Cloudy" : condition
        self.weatherSymbolName = weatherSymbolName.isEmpty ? "cloud.sun.fill" : weatherSymbolName
        self.description = description

        self.humidity = max(0, min(100, humidity))
        self.dewPoint = (dewPoint.isNaN || dewPoint.isInfinite) ? validTemp : dewPoint
        self.windSpeed = max(0, (windSpeed.isNaN || windSpeed.isInfinite) ? 0 : windSpeed)
        self.windDirection = windDirection
        self.precipitationChance = max(0, min(100, precipitationChance))
        self.uvIndex = max(0, uvIndex)
        self.uvDescription = uvDescription
        self.visibility = max(0, (visibility.isNaN || visibility.isInfinite) ? 10 : visibility)
        self.visibilityDescription = visibilityDescription
        self.pressure = (pressure.isNaN || pressure.isInfinite || pressure <= 0) ? 1013.25 : pressure
        self.pressureTrend = pressureTrend

        if let alert = alert, !alert.isExpired {
            self.alert = alert
        } else {
            self.alert = nil
        }

        self.hourlyForecast = hourlyForecast
        self.dailyForecast = dailyForecast
        self.rainWindow = rainWindow
        self.warmingInsight = warmingInsight
        self.chanceOfRain = max(0, min(100, chanceOfRain))
        self.sunrise = sunrise
        self.sunset = sunset
        self.fetchTimestamp = fetchTimestamp
        self.isCached = isCached
        self.locationStatus = locationStatus
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.cityName = try container.decodeIfPresent(String.self, forKey: .cityName) ?? ""
        self.locationSubtitle = try container.decodeIfPresent(String.self, forKey: .locationSubtitle) ?? ""
        self.latitude = try container.decodeIfPresent(Double.self, forKey: .latitude)
        self.longitude = try container.decodeIfPresent(Double.self, forKey: .longitude)
        self.temperature = try container.decode(Double.self, forKey: .temperature)
        self.condition = try container.decode(String.self, forKey: .condition)
        self.highTemperature = try container.decode(Double.self, forKey: .highTemperature)
        self.lowTemperature = try container.decode(Double.self, forKey: .lowTemperature)
        self.feelsLike = try container.decodeIfPresent(Double.self, forKey: .feelsLike) ?? self.temperature
        self.weatherSymbolName = try container.decodeIfPresent(String.self, forKey: .weatherSymbolName) ?? "cloud.sun.fill"
        self.description = try container.decodeIfPresent(String.self, forKey: .description) ?? ""
        self.humidity = try container.decodeIfPresent(Int.self, forKey: .humidity) ?? 0
        self.dewPoint = try container.decodeIfPresent(Double.self, forKey: .dewPoint) ?? self.temperature
        self.windSpeed = try container.decodeIfPresent(Double.self, forKey: .windSpeed) ?? 0
        self.windDirection = try container.decodeIfPresent(String.self, forKey: .windDirection) ?? ""
        self.precipitationChance = try container.decodeIfPresent(Int.self, forKey: .precipitationChance) ?? 0
        self.uvIndex = try container.decodeIfPresent(Int.self, forKey: .uvIndex) ?? 0
        self.uvDescription = try container.decodeIfPresent(String.self, forKey: .uvDescription) ?? ""
        self.visibility = try container.decodeIfPresent(Double.self, forKey: .visibility) ?? 10
        self.visibilityDescription = try container.decodeIfPresent(String.self, forKey: .visibilityDescription) ?? ""
        self.pressure = try container.decodeIfPresent(Double.self, forKey: .pressure) ?? 1013.25
        self.pressureTrend = try container.decodeIfPresent(String.self, forKey: .pressureTrend) ?? ""
        let decodedAlert = try container.decodeIfPresent(WeatherAlert.self, forKey: .alert)
        self.alert = (decodedAlert?.isExpired == false) ? decodedAlert : nil
        self.hourlyForecast = try container.decodeIfPresent([HourlyWeather].self, forKey: .hourlyForecast) ?? []
        self.dailyForecast = try container.decodeIfPresent([DailyWeather].self, forKey: .dailyForecast) ?? []
        self.rainWindow = try container.decodeIfPresent(RainWindow.self, forKey: .rainWindow)
        self.warmingInsight = try container.decodeIfPresent(String.self, forKey: .warmingInsight) ?? ""
        self.chanceOfRain = try container.decodeIfPresent(Int.self, forKey: .chanceOfRain) ?? 0
        self.sunrise = try container.decodeIfPresent(String.self, forKey: .sunrise) ?? ""
        self.sunset = try container.decodeIfPresent(String.self, forKey: .sunset) ?? ""
        self.fetchTimestamp = try container.decodeIfPresent(Date.self, forKey: .fetchTimestamp) ?? Date()
        self.isCached = try container.decodeIfPresent(Bool.self, forKey: .isCached) ?? false
        self.locationStatus = try container.decodeIfPresent(LocationStatus.self, forKey: .locationStatus) ?? .live
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(cityName, forKey: .cityName)
        try container.encode(locationSubtitle, forKey: .locationSubtitle)
        try container.encode(latitude, forKey: .latitude)
        try container.encode(longitude, forKey: .longitude)
        try container.encode(temperature, forKey: .temperature)
        try container.encode(condition, forKey: .condition)
        try container.encode(highTemperature, forKey: .highTemperature)
        try container.encode(lowTemperature, forKey: .lowTemperature)
        try container.encode(feelsLike, forKey: .feelsLike)
        try container.encode(weatherSymbolName, forKey: .weatherSymbolName)
        try container.encode(description, forKey: .description)
        try container.encode(humidity, forKey: .humidity)
        try container.encode(dewPoint, forKey: .dewPoint)
        try container.encode(windSpeed, forKey: .windSpeed)
        try container.encode(windDirection, forKey: .windDirection)
        try container.encode(precipitationChance, forKey: .precipitationChance)
        try container.encode(uvIndex, forKey: .uvIndex)
        try container.encode(uvDescription, forKey: .uvDescription)
        try container.encode(visibility, forKey: .visibility)
        try container.encode(visibilityDescription, forKey: .visibilityDescription)
        try container.encode(pressure, forKey: .pressure)
        try container.encode(pressureTrend, forKey: .pressureTrend)
        try container.encode(alert, forKey: .alert)
        try container.encode(hourlyForecast, forKey: .hourlyForecast)
        try container.encode(dailyForecast, forKey: .dailyForecast)
        try container.encode(rainWindow, forKey: .rainWindow)
        try container.encode(warmingInsight, forKey: .warmingInsight)
        try container.encode(chanceOfRain, forKey: .chanceOfRain)
        try container.encode(sunrise, forKey: .sunrise)
        try container.encode(sunset, forKey: .sunset)
        try container.encode(fetchTimestamp, forKey: .fetchTimestamp)
        try container.encode(isCached, forKey: .isCached)
        try container.encode(locationStatus, forKey: .locationStatus)
    }

    public func asCached(isCached: Bool = true, locationStatus: LocationStatus? = nil) -> Weather {
        Weather(
            cityName: self.cityName,
            locationSubtitle: self.locationSubtitle,
            latitude: self.latitude,
            longitude: self.longitude,
            temperature: self.temperature,
            condition: self.condition,
            highTemperature: self.highTemperature,
            lowTemperature: self.lowTemperature,
            feelsLike: self.feelsLike,
            weatherSymbolName: self.weatherSymbolName,
            description: self.description,
            humidity: self.humidity,
            dewPoint: self.dewPoint,
            windSpeed: self.windSpeed,
            windDirection: self.windDirection,
            precipitationChance: self.precipitationChance,
            uvIndex: self.uvIndex,
            uvDescription: self.uvDescription,
            visibility: self.visibility,
            visibilityDescription: self.visibilityDescription,
            pressure: self.pressure,
            pressureTrend: self.pressureTrend,
            alert: self.alert,
            hourlyForecast: self.hourlyForecast,
            dailyForecast: self.dailyForecast,
            rainWindow: self.rainWindow,
            warmingInsight: self.warmingInsight,
            chanceOfRain: self.chanceOfRain,
            sunrise: self.sunrise,
            sunset: self.sunset,
            fetchTimestamp: self.fetchTimestamp,
            isCached: isCached,
            locationStatus: locationStatus ?? self.locationStatus
        )
    }

    public var isDaylight: Bool {
        if let firstHourly = hourlyForecast.first {
            return firstHourly.isDaylight
        }
        let sym = weatherSymbolName.lowercased()
        if sym.contains("moon") {
            return false
        }
        return true
    }

    public func withCityName(_ newName: String, subtitle: String? = nil, status: LocationStatus? = nil) -> Weather {
        Weather(
            cityName: newName,
            locationSubtitle: subtitle ?? self.locationSubtitle,
            latitude: self.latitude,
            longitude: self.longitude,
            temperature: self.temperature,
            condition: self.condition,
            highTemperature: self.highTemperature,
            lowTemperature: self.lowTemperature,
            feelsLike: self.feelsLike,
            weatherSymbolName: self.weatherSymbolName,
            description: self.description,
            humidity: self.humidity,
            dewPoint: self.dewPoint,
            windSpeed: self.windSpeed,
            windDirection: self.windDirection,
            precipitationChance: self.precipitationChance,
            uvIndex: self.uvIndex,
            uvDescription: self.uvDescription,
            visibility: self.visibility,
            visibilityDescription: self.visibilityDescription,
            pressure: self.pressure,
            pressureTrend: self.pressureTrend,
            alert: self.alert,
            hourlyForecast: self.hourlyForecast,
            dailyForecast: self.dailyForecast,
            rainWindow: self.rainWindow,
            warmingInsight: self.warmingInsight,
            chanceOfRain: self.chanceOfRain,
            sunrise: self.sunrise,
            sunset: self.sunset,
            fetchTimestamp: self.fetchTimestamp,
            isCached: self.isCached,
            locationStatus: status ?? self.locationStatus
        )
    }

    public func withStatus(_ status: LocationStatus) -> Weather {
        withCityName(self.cityName, subtitle: self.locationSubtitle, status: status)
    }
}

// MARK: - WidgetSnapshot + Weather Extension

extension WidgetSnapshot {
    public init(from weather: Weather, updatedAt: Date = Date()) {
        let city = weather.cityName.isEmpty ? "UpThere" : weather.cityName
        let rainChance = max(0, min(100, weather.chanceOfRain))

        self.init(
            city: city,
            latitude: weather.latitude,
            longitude: weather.longitude,
            temp: Int(round(weather.temperature)),
            feelsLike: Int(round(weather.feelsLike)),
            high: Int(round(weather.highTemperature)),
            low: Int(round(weather.lowTemperature)),
            condition: weather.condition.isEmpty ? "Partly Cloudy" : weather.condition,
            symbolName: weather.weatherSymbolName.isEmpty ? "cloud.sun.fill" : weather.weatherSymbolName,
            rainChance: rainChance,
            rainInsight: Self.makeRainInsight(weather: weather, rainChance: rainChance),
            hourly: Self.makeHourlySnapshots(from: weather.hourlyForecast, updatedAt: updatedAt),
            daily: Self.makeDailySnapshots(from: weather.dailyForecast),
            updatedAt: updatedAt,
            locationStatus: weather.locationStatus
        )
    }

    private static func makeRainInsight(weather: Weather, rainChance: Int) -> String {
        if let window = weather.rainWindow, !window.title.isEmpty {
            return "\(window.title) · \(rainChance)%"
        } else if rainChance > 0 {
            return "\(rainChance)% chance of rain today"
        } else {
            return "No rain expected today"
        }
    }

    private static func makeHourlySnapshots(from hourly: [HourlyWeather], updatedAt: Date) -> [WidgetHourlySnapshot] {
        let calendar = Calendar.current
        let currentHour = calendar.component(.hour, from: updatedAt)
        return hourly.prefix(12).enumerated().map { idx, hour in
            let itemHour = calendar.component(.hour, from: hour.date)
            let timeLabel = (idx == 0 || itemHour == currentHour) ? "Now" : hour.date.formatted(.dateTime.hour())
            return WidgetHourlySnapshot(
                id: hour.id.uuidString,
                time: timeLabel,
                temp: Int(round(hour.temperature)),
                symbol: hour.symbolName.isEmpty ? "cloud.sun.fill" : hour.symbolName,
                rainProb: max(0, min(100, Int(round(hour.precipitationChance * 100)))),
                date: hour.date
            )
        }
    }

    private static func makeDailySnapshots(from daily: [DailyWeather]) -> [WidgetDailySnapshot] {
        daily.prefix(5).enumerated().map { idx, day in
            WidgetDailySnapshot(
                id: day.id.uuidString,
                day: idx == 0 ? "Today" : day.dayName,
                symbol: day.symbolName.isEmpty ? "cloud.sun.fill" : day.symbolName,
                low: Int(round(day.lowTemperature)),
                high: Int(round(day.highTemperature)),
                rainProb: max(0, min(100, Int(round(day.precipitationProbability * 100))))
            )
        }
    }
}
