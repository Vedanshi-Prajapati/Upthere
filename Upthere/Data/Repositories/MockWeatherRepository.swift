import Foundation
import CoreLocation
#if DEBUG
/// Lock-protected mock repository for testing and debug previews.
/// Invariant: All mutable state (`mockWeather`, `errorToThrow`, `delayNanoseconds`, `fetchCallCount`)
/// is synchronized via `lock` to ensure thread-safe access from any concurrency context.
final class MockWeatherRepository: WeatherRepository, @unchecked Sendable {
    private let lock = NSLock()
    private var _mockWeather: Weather?
    private var _errorToThrow: Error?
    private var _delayNanoseconds: UInt64
    private var _fetchCallCount: Int = 0

    var mockWeather: Weather? {
        get { lock.withLock { _mockWeather } }
        set { lock.withLock { _mockWeather = newValue } }
    }

    var errorToThrow: Error? {
        get { lock.withLock { _errorToThrow } }
        set { lock.withLock { _errorToThrow = newValue } }
    }

    var delayNanoseconds: UInt64 {
        get { lock.withLock { _delayNanoseconds } }
        set { lock.withLock { _delayNanoseconds = newValue } }
    }

    var fetchCallCount: Int {
        lock.withLock { _fetchCallCount }
    }

    init(
        mockWeather: Weather? = nil,
        shouldFail: Bool = false,
        errorToThrow: Error? = nil,
        delayNanoseconds: UInt64 = 50_000_000
    ) {
        self._mockWeather = mockWeather
        self._delayNanoseconds = delayNanoseconds
        if let error = errorToThrow {
            self._errorToThrow = error
        } else if shouldFail {
            self._errorToThrow = WeatherServiceError.serverError(code: 500)
        } else {
            self._errorToThrow = nil
        }
    }

    func fetchCurrentWeather() async throws -> Weather {
        let (delay, error, weather) = lock.withLock { () -> (UInt64, Error?, Weather?) in
            _fetchCallCount += 1
            return (_delayNanoseconds, _errorToThrow, _mockWeather)
        }
        if delay > 0 {
            // Genuinely optional: sleep cancellation during test teardown is acceptable
            try? await Task.sleep(nanoseconds: delay)
        }
        if let err = error {
            throw err
        }
        return weather ?? Self.makeGhaziabadWeather()
    }

    func fetchWeather(
        for location: CLLocation,
        cityName: String,
        locationSubtitle: String
    ) async throws -> Weather {
        try await fetchWeather(for: location, cityName: cityName, locationSubtitle: locationSubtitle, locationStatus: .live)
    }

    func fetchWeather(
        for location: CLLocation,
        cityName: String,
        locationSubtitle: String,
        locationStatus: LocationStatus
    ) async throws -> Weather {
        let (delay, error, mock, base) = lock.withLock { () -> (UInt64, Error?, Weather?, Weather) in
            _fetchCallCount += 1
            let b = _mockWeather ?? Self.makeGhaziabadWeather()
            return (_delayNanoseconds, _errorToThrow, _mockWeather, b)
        }
        if delay > 0 {
            // Genuinely optional: sleep cancellation during test teardown is acceptable
            try? await Task.sleep(nanoseconds: delay)
        }
        if let err = error {
            throw err
        }
        if let mock = mock {
            return mock
        }
        return Weather(
            cityName: cityName,
            locationSubtitle: locationSubtitle.isEmpty ? base.locationSubtitle : locationSubtitle,
            temperature: base.temperature,
            condition: base.condition,
            highTemperature: base.highTemperature,
            lowTemperature: base.lowTemperature,
            feelsLike: base.feelsLike,
            weatherSymbolName: base.weatherSymbolName,
            description: base.description,
            humidity: base.humidity,
            dewPoint: base.dewPoint,
            windSpeed: base.windSpeed,
            windDirection: base.windDirection,
            precipitationChance: base.precipitationChance,
            uvIndex: base.uvIndex,
            uvDescription: base.uvDescription,
            visibility: base.visibility,
            visibilityDescription: base.visibilityDescription,
            pressure: base.pressure,
            pressureTrend: base.pressureTrend,
            alert: base.alert,
            hourlyForecast: base.hourlyForecast,
            dailyForecast: base.dailyForecast,
            rainWindow: base.rainWindow,
            warmingInsight: base.warmingInsight,
            chanceOfRain: base.chanceOfRain,
            sunrise: base.sunrise,
            sunset: base.sunset,
            fetchTimestamp: base.fetchTimestamp,
            isCached: base.isCached,
            locationStatus: base.locationStatus != .live ? base.locationStatus : locationStatus
        )
    }

    private struct MockHourSpec {
        let offset: Int
        let temp: Double
        let feels: Double
        let rain: Double
        let amount: Double
        let wind: Double
        let gust: Double
        let uv: Int
        let cloud: Double
        let symbol: String
        let daylight: Bool
    }

    private static let ghaziabadHourSpecs: [MockHourSpec] = [
        .init(
            offset: 0, temp: 28, feels: 30, rain: 0.05, amount: 0.0,
            wind: 10, gust: 14, uv: 3, cloud: 0.30, symbol: "cloud.sun.fill", daylight: true
        ),
        .init(
            offset: 1, temp: 29, feels: 31, rain: 0.05, amount: 0.0,
            wind: 11, gust: 15, uv: 5, cloud: 0.35, symbol: "sun.max.fill", daylight: true
        ),
        .init(
            offset: 2, temp: 31, feels: 33, rain: 0.07, amount: 0.0,
            wind: 13, gust: 17, uv: 7, cloud: 0.40, symbol: "sun.max.fill", daylight: true
        ),
        .init(
            offset: 3, temp: 32, feels: 34, rain: 0.10, amount: 0.0,
            wind: 14, gust: 18, uv: 9, cloud: 0.45, symbol: "cloud.sun.fill", daylight: true
        ),
        .init(
            offset: 4, temp: 33, feels: 36, rain: 0.15, amount: 0.0,
            wind: 16, gust: 22, uv: 11, cloud: 0.50, symbol: "cloud.sun.fill", daylight: true
        ),
        .init(
            offset: 5, temp: 35, feels: 38, rain: 0.20, amount: 0.0,
            wind: 18, gust: 25, uv: 10, cloud: 0.60, symbol: "cloud.fill", daylight: true
        ),
        .init(
            offset: 6, temp: 34, feels: 37, rain: 0.30, amount: 0.2,
            wind: 20, gust: 28, uv: 8, cloud: 0.70, symbol: "cloud.fill", daylight: true
        ),
        .init(
            offset: 7, temp: 33, feels: 36, rain: 0.42, amount: 1.5,
            wind: 22, gust: 30, uv: 5, cloud: 0.85, symbol: "cloud.bolt.rain.fill", daylight: true
        ),
        .init(
            offset: 8, temp: 31, feels: 34, rain: 0.65, amount: 4.0,
            wind: 25, gust: 35, uv: 2, cloud: 0.95, symbol: "cloud.rain.fill", daylight: true
        ),
        .init(
            offset: 9, temp: 30, feels: 33, rain: 0.70, amount: 5.5,
            wind: 24, gust: 34, uv: 1, cloud: 0.95, symbol: "cloud.rain.fill", daylight: true
        ),
        .init(
            offset: 10, temp: 29, feels: 31, rain: 0.60, amount: 3.0,
            wind: 20, gust: 28, uv: 0, cloud: 0.90, symbol: "cloud.rain.fill", daylight: false
        ),
        .init(
            offset: 11, temp: 28, feels: 30, rain: 0.38, amount: 0.8,
            wind: 16, gust: 22, uv: 0, cloud: 0.80, symbol: "cloud.drizzle.fill", daylight: false
        ),
        .init(
            offset: 12, temp: 28, feels: 29, rain: 0.18, amount: 0.0,
            wind: 13, gust: 18, uv: 0, cloud: 0.70, symbol: "cloud.fill", daylight: false
        ),
        .init(
            offset: 13, temp: 27, feels: 28, rain: 0.12, amount: 0.0,
            wind: 11, gust: 15, uv: 0, cloud: 0.55, symbol: "cloud.fill", daylight: false
        ),
        .init(
            offset: 14, temp: 27, feels: 28, rain: 0.08, amount: 0.0,
            wind: 10, gust: 13, uv: 0, cloud: 0.40, symbol: "moon.fill", daylight: false
        ),
        .init(
            offset: 15, temp: 26, feels: 27, rain: 0.05, amount: 0.0,
            wind: 8, gust: 11, uv: 0, cloud: 0.30, symbol: "moon.stars.fill", daylight: false
        ),
        .init(
            offset: 16, temp: 25, feels: 26, rain: 0.05, amount: 0.0,
            wind: 8, gust: 10, uv: 0, cloud: 0.25, symbol: "moon.stars.fill", daylight: false
        ),
        .init(
            offset: 17, temp: 25, feels: 26, rain: 0.05, amount: 0.0,
            wind: 7, gust: 10, uv: 0, cloud: 0.20, symbol: "moon.stars.fill", daylight: false
        ),
        .init(
            offset: 18, temp: 24, feels: 25, rain: 0.02, amount: 0.0,
            wind: 7, gust: 9, uv: 0, cloud: 0.18, symbol: "moon.stars.fill", daylight: false
        ),
        .init(
            offset: 19, temp: 24, feels: 25, rain: 0.02, amount: 0.0,
            wind: 6, gust: 9, uv: 0, cloud: 0.15, symbol: "moon.stars.fill", daylight: false
        ),
        .init(
            offset: 20, temp: 25, feels: 26, rain: 0.05, amount: 0.0,
            wind: 7, gust: 10, uv: 1, cloud: 0.20, symbol: "sunrise.fill", daylight: true
        ),
        .init(
            offset: 21, temp: 27, feels: 28, rain: 0.05, amount: 0.0,
            wind: 8, gust: 12, uv: 3, cloud: 0.22, symbol: "sun.max.fill", daylight: true
        ),
        .init(
            offset: 22, temp: 29, feels: 31, rain: 0.05, amount: 0.0,
            wind: 9, gust: 14, uv: 5, cloud: 0.25, symbol: "sun.max.fill", daylight: true
        ),
        .init(
            offset: 23, temp: 31, feels: 33, rain: 0.05, amount: 0.0,
            wind: 10, gust: 15, uv: 7, cloud: 0.28, symbol: "cloud.sun.fill", daylight: true
        )
    ]

    private static func makeGhaziabadHourlyForecast(from baseDate: Date = Date()) -> [HourlyWeather] {
        let calendar = Calendar.current
        return ghaziabadHourSpecs.map { spec in
            let date = calendar.date(byAdding: .hour, value: spec.offset, to: baseDate)
                ?? baseDate.addingTimeInterval(Double(spec.offset) * 3600)
            return HourlyWeather(
                date: date,
                temperature: spec.temp,
                feelsLike: spec.feels,
                precipitationChance: spec.rain,
                precipitationAmount: spec.amount,
                windSpeed: spec.wind,
                windGust: spec.gust,
                uvIndex: spec.uv,
                cloudCover: spec.cloud,
                symbolName: spec.symbol,
                isDaylight: spec.daylight
            )
        }
    }

    private static func makeGhaziabadDailyForecast() -> [DailyWeather] {
        [
            .init(
                dayName: "Today", date: "6 Oct", symbolName: "cloud.bolt.rain.fill",
                precipitationProbability: 0.70, lowTemperature: 25, highTemperature: 35
            ),
            .init(dayName: "Wed", date: "7 Oct", symbolName: "cloud.sun.fill", lowTemperature: 24, highTemperature: 34),
            .init(dayName: "Thu", date: "8 Oct", symbolName: "sun.max.fill", lowTemperature: 23, highTemperature: 33),
            .init(dayName: "Fri", date: "9 Oct", symbolName: "sun.max.fill", lowTemperature: 23, highTemperature: 34),
            .init(dayName: "Sat", date: "10 Oct", symbolName: "cloud.sun.fill", lowTemperature: 24, highTemperature: 33),
            .init(
                dayName: "Sun", date: "11 Oct", symbolName: "cloud.fill",
                precipitationProbability: 0.30, lowTemperature: 24, highTemperature: 31
            ),
            .init(
                dayName: "Mon", date: "12 Oct", symbolName: "cloud.rain.fill",
                precipitationProbability: 0.65, lowTemperature: 23, highTemperature: 29
            ),
            .init(
                dayName: "Tue", date: "13 Oct", symbolName: "cloud.sun.rain.fill",
                precipitationProbability: 0.20, lowTemperature: 22, highTemperature: 31
            ),
            .init(dayName: "Wed", date: "14 Oct", symbolName: "cloud.sun.fill", lowTemperature: 22, highTemperature: 32),
            .init(dayName: "Thu", date: "15 Oct", symbolName: "sun.max.fill", lowTemperature: 23, highTemperature: 33)
        ]
    }

    static func makeGhaziabadWeather(status: LocationStatus = .live) -> Weather {
        let hourly = makeGhaziabadHourlyForecast()
        let daily = makeGhaziabadDailyForecast()

        return Weather(
            cityName: "Ghaziabad",
            locationSubtitle: "Default location · Uttar Pradesh, India",
            temperature: 28,
            condition: "Partly Cloudy",
            highTemperature: 35,
            lowTemperature: 25,
            feelsLike: 30,
            weatherSymbolName: "cloud.sun.fill",
            description: "Hazy sunshine this morning, turning humid. Thunderstorms possible from 4 PM.",
            humidity: 51,
            dewPoint: 22,
            windSpeed: 10,
            windDirection: "From northwest",
            precipitationChance: 5,
            uvIndex: 2,
            uvDescription: "Low",
            visibility: 6,
            visibilityDescription: "Haze",
            pressure: 1006,
            pressureTrend: "Falling",
            alert: WeatherAlert(
                source: "IMD",
                title: "Yellow Alert · Thunderstorm",
                validUntil: "Until 9:00 PM",
                details: "Scattered thunderstorms with gusty winds possible later this afternoon.",
                detailsURL: URL(string: "https://mausam.imd.gov.in")
            ),
            hourlyForecast: hourly,
            dailyForecast: daily,
            rainWindow: RainWindow(
                title: "Rain likely later",
                timeRange: "4:00 PM – 6:30 PM",
                detail: "Most likely near 5 PM, at 70% probability."
            ),
            warmingInsight: "+7° warming from 8 AM to 1 PM",
            chanceOfRain: 70,
            sunrise: "6:12 AM",
            sunset: "5:51 PM",
            locationStatus: status
        )
    }

    static func makeWeather(condition: String, symbolName: String, temperature: Double = 24, status: LocationStatus = .live) -> Weather {
        let base = makeGhaziabadWeather()
        return Weather(
            cityName: "Ghaziabad",
            locationSubtitle: "Default location · Uttar Pradesh, India",
            temperature: temperature,
            condition: condition,
            highTemperature: temperature + 6,
            lowTemperature: temperature - 4,
            feelsLike: temperature + 2,
            weatherSymbolName: symbolName,
            description: "\(condition) conditions across the area today.",
            humidity: base.humidity,
            dewPoint: base.dewPoint,
            windSpeed: base.windSpeed,
            windDirection: base.windDirection,
            precipitationChance: base.precipitationChance,
            uvIndex: base.uvIndex,
            uvDescription: base.uvDescription,
            visibility: base.visibility,
            visibilityDescription: base.visibilityDescription,
            pressure: base.pressure,
            pressureTrend: base.pressureTrend,
            alert: base.alert,
            hourlyForecast: base.hourlyForecast,
            dailyForecast: base.dailyForecast,
            rainWindow: base.rainWindow,
            warmingInsight: base.warmingInsight,
            chanceOfRain: base.chanceOfRain,
            sunrise: base.sunrise,
            sunset: base.sunset
        )
    }
}
#endif
