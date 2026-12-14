import Foundation
import CoreLocation
import CoreSpotlight
import UniformTypeIdentifiers
import os

@MainActor
public protocol SpotlightIndexing: Sendable {
    func indexWeather(_ weather: Weather) async
}

@MainActor
final class SpotlightService: SpotlightIndexing {
    static let shared = SpotlightService()

    static let weatherDomain = "com.vedanshi.upthere.weather"
    static let locationsDomain = "com.vedanshi.upthere.locations"

    private let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.vedanshi.upthereapp", category: "Spotlight")
    private let index = CSSearchableIndex.default()
    private var indexedCoordinates: [String: CLLocationCoordinate2D] = [:]

    private init() {}

    func cachedCoordinate(for cityName: String) -> CLLocationCoordinate2D? {
        indexedCoordinates[cityName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()]
    }

    // MARK: - Weather Indexing

    /// Indexes the current live weather into iOS Spotlight
    func indexWeather(_ weather: Weather) {
        let tempInt = Int(round(weather.temperature))
        let highInt = Int(round(weather.highTemperature))
        let lowInt = Int(round(weather.lowTemperature))
        let rainChance = weather.chanceOfRain

        let attributeSet = CSSearchableItemAttributeSet(contentType: .content)
        attributeSet.title = "\(weather.cityName) Weather · \(tempInt)° \(weather.condition)"
        let feelsInt = Int(round(weather.feelsLike))
        attributeSet.contentDescription =
            "Feels like \(feelsInt)°. High \(highInt)°, Low \(lowInt)°. "
            + "\(rainChance)% chance of rain. \(weather.description)"
        attributeSet.keywords = [
            "Weather",
            "UpThere",
            "Forecast",
            "Temperature",
            "Rain",
            "Radar",
            "Atmosphere",
            weather.cityName,
            weather.condition
        ]
        attributeSet.containerTitle = "UpThere Weather"
        attributeSet.containerDisplayName = "UpThere"

        let identifier = "weather.\(weather.cityName.lowercased().replacingOccurrences(of: " ", with: "_"))"
        let item = CSSearchableItem(
            uniqueIdentifier: identifier,
            domainIdentifier: Self.weatherDomain,
            attributeSet: attributeSet
        )
        // Keep fresh for 4 hours
        item.expirationDate = Date().addingTimeInterval(4 * 3600)

        let latStr = weather.latitude.map { "\($0)" } ?? "nil"
        let lonStr = weather.longitude.map { "\($0)" } ?? "nil"
        if let lat = weather.latitude, let lon = weather.longitude {
            let key = weather.cityName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            indexedCoordinates[key] = CLLocationCoordinate2D(latitude: lat, longitude: lon)
        }

        index.indexSearchableItems([item]) { [weak self] error in
            let city = weather.cityName
            if let error = error {
                let errDesc = error.localizedDescription
                self?.logger.error(
                    """
                    Failed to index weather for \(city, privacy: .private) \
                    (\(latStr, privacy: .private), \(lonStr, privacy: .private)): \(errDesc)
                    """
                )
            } else {
                self?.logger.debug(
                    "Indexed weather for \(city, privacy: .private) (\(latStr, privacy: .private), \(lonStr, privacy: .private))"
                )
            }
        }
    }

    // MARK: - Saved Locations Indexing

    /// Indexes all saved locations into iOS Spotlight for instant system search
    func indexSavedLocations(_ locations: [SavedLocation]) {
        let items: [CSSearchableItem] = locations.map { loc in
            if let lat = loc.latitude, let lon = loc.longitude {
                let key = loc.cityName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                indexedCoordinates[key] = CLLocationCoordinate2D(latitude: lat, longitude: lon)
            }
            let attributeSet = CSSearchableItemAttributeSet(contentType: .content)
            attributeSet.title = "\(loc.cityName) Forecast"
            let subtitle = loc.regionName.isEmpty ? loc.condition : "\(loc.regionName) · \(loc.condition)"
            attributeSet.contentDescription = subtitle
            attributeSet.keywords = [
                "Weather",
                "UpThere",
                "City",
                "Forecast",
                loc.cityName,
                loc.regionName,
                loc.condition
            ]
            attributeSet.containerTitle = "UpThere Saved Locations"
            attributeSet.containerDisplayName = "UpThere"

            let id = "location.\(loc.cityName.lowercased().replacingOccurrences(of: " ", with: "_"))"
            let item = CSSearchableItem(
                uniqueIdentifier: id,
                domainIdentifier: Self.locationsDomain,
                attributeSet: attributeSet
            )
            item.expirationDate = Date().addingTimeInterval(30 * 24 * 3600)
            return item
        }

        guard !items.isEmpty else { return }

        index.indexSearchableItems(items) { [weak self] error in
            if let error = error {
                self?.logger.error("Failed to index saved locations: \(error.localizedDescription)")
            } else {
                self?.logger.debug("Successfully indexed \(locations.count) saved locations")
            }
        }
    }

    // MARK: - Removal

    func removeWeatherIndex(for cityName: String) {
        logger.debug("Removing weather index for \(cityName, privacy: .private)")
        let id = "weather.\(cityName.lowercased().replacingOccurrences(of: " ", with: "_"))"
        index.deleteSearchableItems(withIdentifiers: [id], completionHandler: nil)
    }

    func removeLocationIndex(for cityName: String) {
        logger.debug("Removing location index for \(cityName, privacy: .private)")
        let id = "location.\(cityName.lowercased().replacingOccurrences(of: " ", with: "_"))"
        index.deleteSearchableItems(withIdentifiers: [id], completionHandler: nil)
    }

    func deindexAll() {
        logger.debug("De-indexing all Spotlight items")
        index.deleteAllSearchableItems(completionHandler: nil)
    }

    // MARK: - Resolution

    /// Resolves city name from Spotlight selection identifier
    func resolveCityName(from identifier: String) -> String? {
        if identifier.hasPrefix("weather.") {
            let slug = String(identifier.dropFirst("weather.".count))
            return slug.replacingOccurrences(of: "_", with: " ").capitalized
        } else if identifier.hasPrefix("location.") {
            let slug = String(identifier.dropFirst("location.".count))
            return slug.replacingOccurrences(of: "_", with: " ").capitalized
        }
        return nil
    }
}
