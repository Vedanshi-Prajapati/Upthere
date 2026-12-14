import Foundation

// MARK: - Domain Models

public nonisolated struct RainWindow: Equatable, Sendable, Codable {
    public let title: String
    public let timeRange: String
    public let detail: String

    public init(title: String, timeRange: String, detail: String) {
        self.title = title
        self.timeRange = timeRange
        self.detail = detail
    }
}

public nonisolated struct WeatherAlert: Equatable, Sendable, Codable, Identifiable {
    public let id: String
    public let source: String
    public let title: String
    public let validUntil: String
    public let details: String?
    public let detailsURL: URL?
    public let severity: String?
    public let expirationDate: Date?

    public init(
        id: String? = nil,
        source: String,
        title: String,
        validUntil: String,
        details: String? = nil,
        detailsURL: URL? = nil,
        severity: String? = nil,
        expirationDate: Date? = nil
    ) {
        self.id = id ?? "\(source)_\(title)_\(validUntil)"
        self.source = source
        self.title = title
        self.validUntil = validUntil
        self.details = details
        self.detailsURL = detailsURL
        self.severity = severity
        self.expirationDate = expirationDate
    }

    public var isExpired: Bool {
        if let expirationDate = expirationDate {
            return expirationDate < Date()
        }
        return false
    }

    enum CodingKeys: String, CodingKey {
        case id, source, title, validUntil, details, detailsURL, severity, expirationDate
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let source = try container.decode(String.self, forKey: .source)
        let title = try container.decode(String.self, forKey: .title)
        let validUntil = try container.decode(String.self, forKey: .validUntil)
        self.id = try container.decodeIfPresent(String.self, forKey: .id) ?? "\(source)_\(title)_\(validUntil)"
        self.source = source
        self.title = title
        self.validUntil = validUntil
        self.details = try container.decodeIfPresent(String.self, forKey: .details)
        self.detailsURL = try container.decodeIfPresent(URL.self, forKey: .detailsURL)
        self.severity = try container.decodeIfPresent(String.self, forKey: .severity)
        self.expirationDate = try container.decodeIfPresent(Date.self, forKey: .expirationDate)
    }
}

public nonisolated struct DailyWeather: Equatable, Sendable, Identifiable, Codable {
    public let id: UUID
    public let dayName: String
    public let date: String
    public let symbolName: String
    public let precipitationProbability: Double
    public let lowTemperature: Double
    public let highTemperature: Double

    public init(
        id: UUID = UUID(),
        dayName: String,
        date: String,
        symbolName: String,
        precipitationProbability: Double = 0,
        lowTemperature: Double,
        highTemperature: Double
    ) {
        self.id = id
        self.dayName = dayName
        self.date = date
        self.symbolName = symbolName.isEmpty ? "cloud.sun.fill" : symbolName
        let p = precipitationProbability.isNaN || precipitationProbability.isInfinite ? 0.0 : precipitationProbability
        self.precipitationProbability = max(0.0, min(1.0, p))

        let rawLow = lowTemperature.isNaN || lowTemperature.isInfinite ? 20.0 : lowTemperature
        let rawHigh = highTemperature.isNaN || highTemperature.isInfinite ? 25.0 : highTemperature
        self.lowTemperature = min(rawLow, rawHigh)
        self.highTemperature = max(rawLow, rawHigh)
    }
}

public nonisolated struct HourlyWeather: Equatable, Sendable, Identifiable, Codable {
    public let id: UUID
    public let date: Date
    public let temperature: Double
    public let feelsLike: Double
    public let precipitationChance: Double // 0.0 – 1.0
    public let precipitationAmount: Double // mm
    public let windSpeed: Double // km/h
    public let windGust: Double // km/h
    public let uvIndex: Int
    public let cloudCover: Double // 0.0 – 1.0
    public let symbolName: String
    public let isDaylight: Bool
    private let customTimeString: String?

    private enum CodingKeys: String, CodingKey {
        case id, date, temperature, feelsLike, precipitationChance, precipitationAmount
        case windSpeed, windGust, uvIndex, cloudCover, symbolName, isDaylight
    }

    public var precipitationProbability: Double { precipitationChance }
    public var wind: Double { windSpeed }
    public var gust: Double { windGust }
    public var symbol: String { symbolName }

    public var time: String {
        if let customTimeString {
            return customTimeString
        }
        return date.formatted(.dateTime.hour())
    }

    public init(
        id: UUID = UUID(),
        date: Date = Date(),
        temperature: Double,
        feelsLike: Double? = nil,
        precipitationChance: Double,
        precipitationAmount: Double = 0.0,
        windSpeed: Double = 0.0,
        windGust: Double = 0.0,
        uvIndex: Int = 0,
        cloudCover: Double = 0.0,
        symbolName: String = "cloud.sun.fill",
        isDaylight: Bool = true
    ) {
        self.id = id
        self.date = date
        self.customTimeString = nil

        if temperature.isNaN || temperature.isInfinite {
            self.temperature = 20.0
        } else {
            self.temperature = temperature
        }

        let fl = feelsLike ?? self.temperature
        self.feelsLike = (fl.isNaN || fl.isInfinite) ? self.temperature : fl

        let p = precipitationChance.isNaN || precipitationChance.isInfinite ? 0.0 : precipitationChance
        self.precipitationChance = max(0.0, min(1.0, p))

        let pa = precipitationAmount.isNaN || precipitationAmount.isInfinite ? 0.0 : precipitationAmount
        self.precipitationAmount = max(0.0, pa)

        let w = windSpeed.isNaN || windSpeed.isInfinite ? 0.0 : windSpeed
        self.windSpeed = max(0.0, w)

        let g = windGust.isNaN || windGust.isInfinite ? self.windSpeed : windGust
        self.windGust = max(self.windSpeed, g)

        self.uvIndex = max(0, uvIndex)

        let c = cloudCover.isNaN || cloudCover.isInfinite ? 0.0 : cloudCover
        self.cloudCover = max(0.0, min(1.0, c))

        self.symbolName = symbolName.isEmpty ? "cloud.sun.fill" : symbolName
        self.isDaylight = isDaylight
    }

    public init(
        id: UUID = UUID(),
        time: String? = nil,
        date: Date = Date(),
        temperature: Double,
        feelsLike: Double? = nil,
        precipitationProbability: Double,
        precipitationAmount: Double = 0.0,
        windSpeed: Double = 0.0,
        windGust: Double = 0.0,
        uvIndex: Int = 0,
        cloudCover: Double = 0.0,
        symbolName: String = "cloud.sun.fill",
        isDaylight: Bool = true
    ) {
        self.id = id
        self.date = date
        self.customTimeString = time

        if temperature.isNaN || temperature.isInfinite {
            self.temperature = 20.0
        } else {
            self.temperature = temperature
        }

        let fl = feelsLike ?? self.temperature
        self.feelsLike = (fl.isNaN || fl.isInfinite) ? self.temperature : fl

        let p = precipitationProbability.isNaN || precipitationProbability.isInfinite ? 0.0 : precipitationProbability
        self.precipitationChance = max(0.0, min(1.0, p))

        let pa = precipitationAmount.isNaN || precipitationAmount.isInfinite ? 0.0 : precipitationAmount
        self.precipitationAmount = max(0.0, pa)

        let w = windSpeed.isNaN || windSpeed.isInfinite ? 0.0 : windSpeed
        self.windSpeed = max(0.0, w)

        let g = windGust.isNaN || windGust.isInfinite ? self.windSpeed : windGust
        self.windGust = max(self.windSpeed, g)

        self.uvIndex = max(0, uvIndex)

        let c = cloudCover.isNaN || cloudCover.isInfinite ? 0.0 : cloudCover
        self.cloudCover = max(0.0, min(1.0, c))

        self.symbolName = symbolName.isEmpty ? "cloud.sun.fill" : symbolName
        self.isDaylight = isDaylight
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        self.date = try container.decodeIfPresent(Date.self, forKey: .date) ?? Date()
        self.temperature = try container.decode(Double.self, forKey: .temperature)
        self.feelsLike = try container.decodeIfPresent(Double.self, forKey: .feelsLike) ?? self.temperature
        self.precipitationChance = try container.decode(Double.self, forKey: .precipitationChance)
        self.precipitationAmount = try container.decodeIfPresent(Double.self, forKey: .precipitationAmount) ?? 0.0
        self.windSpeed = try container.decodeIfPresent(Double.self, forKey: .windSpeed) ?? 0.0
        self.windGust = try container.decodeIfPresent(Double.self, forKey: .windGust) ?? self.windSpeed
        self.uvIndex = try container.decodeIfPresent(Int.self, forKey: .uvIndex) ?? 0
        self.cloudCover = try container.decodeIfPresent(Double.self, forKey: .cloudCover) ?? 0.0
        self.symbolName = try container.decodeIfPresent(String.self, forKey: .symbolName) ?? "cloud.sun.fill"
        self.isDaylight = try container.decodeIfPresent(Bool.self, forKey: .isDaylight) ?? true
        self.customTimeString = nil
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(date, forKey: .date)
        try container.encode(temperature, forKey: .temperature)
        try container.encode(feelsLike, forKey: .feelsLike)
        try container.encode(precipitationChance, forKey: .precipitationChance)
        try container.encode(precipitationAmount, forKey: .precipitationAmount)
        try container.encode(windSpeed, forKey: .windSpeed)
        try container.encode(windGust, forKey: .windGust)
        try container.encode(uvIndex, forKey: .uvIndex)
        try container.encode(cloudCover, forKey: .cloudCover)
        try container.encode(symbolName, forKey: .symbolName)
        try container.encode(isDaylight, forKey: .isDaylight)
    }
}

public nonisolated enum LocationBannerAction: String, Equatable, Codable, Sendable {
    case openSettings
    case retry
}

public nonisolated enum LocationStatus: String, Equatable, Codable, Sendable {
    case live
    case denied
    case restricted
    case servicesDisabled
    case timedOut
    case unavailable
    case savedCity

    public var isFallbackLocation: Bool {
        switch self {
        case .live, .savedCity:
            return false
        case .denied, .restricted, .servicesDisabled, .timedOut, .unavailable:
            return true
        }
    }

    public var bannerCopy: String? {
        switch self {
        case .live, .savedCity:
            return nil
        case .denied:
            return String(localized: "Location access is off. Using Ghaziabad. Open Settings")
        case .timedOut:
            return String(localized: "Couldn't get your location. Using Ghaziabad. Retry")
        case .servicesDisabled:
            return String(localized: "Location services are disabled. Using Ghaziabad. Open Settings")
        case .restricted:
            return String(localized: "Location access is restricted. Using Ghaziabad. Open Settings")
        case .unavailable:
            return String(localized: "Location is unavailable. Using Ghaziabad. Retry")
        }
    }

    public var bannerAction: LocationBannerAction? {
        switch self {
        case .live, .savedCity:
            return nil
        case .denied, .servicesDisabled, .restricted:
            return .openSettings
        case .timedOut, .unavailable:
            return .retry
        }
    }
}

