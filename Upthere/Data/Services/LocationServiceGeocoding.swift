import CoreLocation
import Foundation
@preconcurrency import MapKit
import os

extension LocationService {
    static let presetCities: [(name: String, lat: Double, lon: Double)] = [
        ("Sydney", -33.8688, 151.2093),
        ("Cupertino", 37.3230, -122.0322),
        ("San Francisco", 37.7749, -122.4194),
        ("New York", 40.7128, -74.0060),
        ("London", 51.5074, -0.1278),
        ("Tokyo", 35.6762, 139.6503),
        ("Paris", 48.8566, 2.3522),
        ("Berlin", 52.5200, 13.4050),
        ("Dubai", 25.2048, 55.2708),
        ("Singapore", 1.3521, 103.8198),
        ("Delhi", 28.6139, 77.2090),
        ("Ghaziabad", 28.6692, 77.4538),
        ("Mumbai", 19.0760, 72.8777),
        ("Bengaluru", 12.9716, 77.5946),
        ("Pune", 18.5204, 73.8567),
        ("Jaipur", 26.9124, 75.7873),
        ("Chennai", 13.0827, 80.2707),
        ("Kolkata", 22.5726, 88.3639)
    ]

    func matchSavedOrPresetCity(for location: CLLocation, savedLocations: [SavedLocation]? = nil) -> String? {
        var closestMatch: (name: String, distance: CLLocationDistance)?

        let savedList = savedLocations ?? savedLocationsProvider?() ?? []
        for saved in savedList {
            guard !saved.isCurrentLocation, let lat = saved.latitude, let lon = saved.longitude else { continue }
            let dist = location.distance(from: CLLocation(latitude: lat, longitude: lon))
            if dist <= 25_000, closestMatch.map({ dist < $0.distance }) ?? true {
                closestMatch = (saved.cityName, dist)
            }
        }

        for preset in Self.presetCities {
            let dist = location.distance(from: CLLocation(latitude: preset.lat, longitude: preset.lon))
            if dist <= 25_000, closestMatch.map({ dist < $0.distance }) ?? true {
                closestMatch = (preset.name, dist)
            }
        }

        return closestMatch?.name
    }

    /// Pure reverse geocode: returns (cityName, subtitle) without mutating currentCityName or currentSubtitle.
    func reverseGeocode(location: CLLocation) async -> (cityName: String, subtitle: String) {
        guard isValidCoordinate(location.coordinate) else {
            return (Self.fallbackCityName, "Default location · \(Self.fallbackRegionName)")
        }

        let latRounded = String(format: "%.2f", location.coordinate.latitude)
        let lonRounded = String(format: "%.2f", location.coordinate.longitude)
        let cacheKey = "\(latRounded),\(lonRounded)"

        if let cached = geocodeCache[cacheKey] {
            return (cached.cityName, isReducedAccuracy ? "Approximate location" : formatCurrentDateSubtitle())
        }

        let geocodedCity = await performGeocodingWithTimeout(location: location)
        let subtitle = isReducedAccuracy ? "Approximate location" : formatCurrentDateSubtitle()

        if let geocodedCity, !geocodedCity.isEmpty {
            if geocodeCache.count >= 64 {
                geocodeCache.removeAll()
            }
            geocodeCache[cacheKey] = (geocodedCity, subtitle)
            return (geocodedCity, subtitle)
        } else if let matchedCity = matchSavedOrPresetCity(for: location) {
            let isFallback = location.distance(from: Self.fallbackCoordinate) < 25_000
            let resolvedSubtitle = isFallback ? "Default location · \(Self.fallbackRegionName)" : subtitle
            return (matchedCity, resolvedSubtitle)
        } else {
            return ("Current Location", subtitle)
        }
    }

    private func performGeocodingWithTimeout(location: CLLocation) async -> String? {
        guard geocodeTimeout > .zero else { return nil }
        return await withCheckedContinuation { continuation in
            var didResume = false
            var geocodeTask: Task<Void, Never>?
            var timerTask: Task<Void, Never>?

            func finish(_ value: String?) {
                guard !didResume else { return }
                didResume = true
                geocodeTask?.cancel()
                timerTask?.cancel()
                continuation.resume(returning: value)
            }

            geocodeTask = Task { @MainActor [geocoder] in
                do {
                    let result = try await geocoder.reverseGeocode(location: location)
                    finish(result)
                } catch {
                    let logger = Logger(subsystem: "com.vedanshi.upthereapp", category: "LocationService")
                    logger.error("Reverse geocoding failed: \(error.localizedDescription)")
                    finish(nil)
                }
            }

            timerTask = Task { @MainActor [timeoutSleep, geocodeTimeout] in
                try? await timeoutSleep(geocodeTimeout)
                finish(nil)
            }
        }
    }

    private func formatCurrentDateSubtitle() -> String {
        let prefix = isReducedAccuracy ? "Approximate location" : "Current location"
        let formatted = Date().formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).hour().minute())
        return "\(prefix) · \(formatted)"
    }

    static func forwardGeocodeCity(_ cityName: String) async -> CLLocationCoordinate2D? {
        let trimmed = cityName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = trimmed
        do {
            let response = try await MKLocalSearch(request: request).start()
            return response.mapItems.first?.location.coordinate
        } catch {
            let logger = Logger(subsystem: "com.vedanshi.upthereapp", category: "LocationService")
            logger.error("Forward geocoding failed for \(trimmed): \(error.localizedDescription)")
            return nil
        }
    }
}

