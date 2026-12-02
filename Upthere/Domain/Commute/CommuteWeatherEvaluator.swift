import CoreLocation
import Foundation

struct CommuteLegWeather: Equatable, Sendable, Identifiable {
    let id: Int
    let eta: Date
    let fraction: Double
    let temperature: Double
    let precipitationChance: Double
    let windSpeed: Double
    let symbolName: String
}

enum CommuteWeatherVerdict: Equatable, Sendable {
    case clear
    case breezy
    case possibleRain
    case wetRoute

    var localizedHeadline: LocalizedStringResource {
        switch self {
        case .clear: return "Smooth commute conditions"
        case .breezy: return "Breezy along your route"
        case .possibleRain: return "Light rain possible"
        case .wetRoute: return "Rain expected on route"
        }
    }
}

struct CommuteWeatherSummary: Equatable, Sendable {
    let legs: [CommuteLegWeather]
    let peakPrecipitationChance: Double
    let minTemperature: Double
    let maxTemperature: Double
    let maxWindSpeed: Double
    let verdict: CommuteWeatherVerdict
}

enum CommuteWeatherEvaluator {
    /// Matches each sampled commute point's ETA to the closest hourly forecast entry.
    static func evaluate(
        samples: [CommuteSample],
        hourlyForecast: [HourlyWeather]
    ) -> CommuteWeatherSummary? {
        guard !samples.isEmpty, !hourlyForecast.isEmpty else { return nil }

        let legs: [CommuteLegWeather] = samples.enumerated().map { index, sample in
            let closest = hourlyForecast.min { lhs, rhs in
                abs(lhs.date.timeIntervalSince(sample.eta)) < abs(rhs.date.timeIntervalSince(sample.eta))
            } ?? hourlyForecast[0]

            return CommuteLegWeather(
                id: index,
                eta: sample.eta,
                fraction: sample.fraction,
                temperature: closest.temperature,
                precipitationChance: closest.precipitationChance,
                windSpeed: closest.windSpeed,
                symbolName: closest.symbolName
            )
        }

        let peakPrecip = legs.map(\.precipitationChance).max() ?? 0
        let minTemp = legs.map(\.temperature).min() ?? 0
        let maxTemp = legs.map(\.temperature).max() ?? 0
        let maxWind = legs.map(\.windSpeed).max() ?? 0

        let verdict: CommuteWeatherVerdict
        if peakPrecip >= 0.5 {
            verdict = .wetRoute
        } else if peakPrecip >= 0.25 {
            verdict = .possibleRain
        } else if maxWind >= 25.0 {
            verdict = .breezy
        } else {
            verdict = .clear
        }

        return CommuteWeatherSummary(
            legs: legs,
            peakPrecipitationChance: peakPrecip,
            minTemperature: minTemp,
            maxTemperature: maxTemp,
            maxWindSpeed: maxWind,
            verdict: verdict
        )
    }
}
