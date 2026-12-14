import Foundation
import Observation
import CoreLocation
import os

@Observable
@MainActor
final class SavedLocationsManager {
    static let shared = SavedLocationsManager()

    private let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.vedanshi.upthereapp", category: "SavedLocations")
    private let store: LocationStore
    private let defaults: UserDefaults
    private static let homeLocationIdKey = "upthere.home_location_id"

    private(set) var locations: [SavedLocation] = []
    private(set) var selectedLocationId: UUID?
    private(set) var homeLocationId: UUID?
    private(set) var activeTransientLocation: SavedLocation?
    var saveErrorMessage: String?

    init(store: LocationStore? = nil, defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.store = store ?? FileLocationStore(defaults: defaults)
        if let rawHome = defaults.string(forKey: Self.homeLocationIdKey) {
            self.homeLocationId = UUID(uuidString: rawHome)
        }
        load()
    }

    var savedLocations: [SavedLocation] { locations }

    var selectedLocation: SavedLocation? {
        guard let id = selectedLocationId else { return nil }
        return locations.first { $0.id == id && !$0.isCurrentLocation }
    }

    var homeLocation: SavedLocation? {
        guard let id = homeLocationId else { return nil }
        return locations.first { $0.id == id && !$0.isCurrentLocation }
    }

    func setHomeLocation(_ location: SavedLocation?) {
        if let location, !location.isCurrentLocation {
            homeLocationId = location.id
            defaults.set(location.id.uuidString, forKey: Self.homeLocationIdKey)
        } else {
            homeLocationId = nil
            defaults.removeObject(forKey: Self.homeLocationIdKey)
        }
    }

    func selectLocation(_ location: SavedLocation?) {
        if let location = location, !location.isCurrentLocation {
            self.selectedLocationId = location.id
            let isSaved = locations.contains { $0.id == location.id }
            self.activeTransientLocation = isSaved ? nil : location
            store.saveSelectedLocationId(isSaved ? location.id : nil)
        } else {
            self.selectedLocationId = nil
            self.activeTransientLocation = nil
            store.saveSelectedLocationId(nil)
        }
    }

    private func findExistingDuplicate(_ location: SavedLocation) -> SavedLocation? {
        if location.isCurrentLocation {
            return locations.first(where: { $0.isCurrentLocation })
        }
        guard let lat = location.latitude, let lon = location.longitude else {
            return nil
        }
        let target = CLLocation(latitude: lat, longitude: lon)
        for existing in locations {
            guard !existing.isCurrentLocation,
                  let exLat = existing.latitude,
                  let exLon = existing.longitude else {
                continue
            }
            let existingLoc = CLLocation(latitude: exLat, longitude: exLon)
            if target.distance(from: existingLoc) <= 5000.0 { // within ~5 km
                return existing
            }
        }
        return nil
    }

    func isDuplicate(_ location: SavedLocation) -> Bool {
        findExistingDuplicate(location) != nil
    }

    @discardableResult
    func addLocation(_ location: SavedLocation) -> SavedLocation {
        if let existing = findExistingDuplicate(location) {
            return existing
        }
        locations.append(location)
        ensureCurrentLocationPinned()
        save()
        return location
    }

    func removeLocation(id: UUID) {
        // Never remove current location
        guard let target = locations.first(where: { $0.id == id }), !target.isCurrentLocation else {
            return
        }
        locations.removeAll { $0.id == id && !$0.isCurrentLocation }
        if selectedLocationId == id {
            selectedLocationId = nil
            store.saveSelectedLocationId(nil)
        }
        if homeLocationId == id {
            setHomeLocation(nil)
        }
        SpotlightService.shared.removeLocationIndex(for: target.cityName)
        SpotlightService.shared.removeWeatherIndex(for: target.cityName)
        ensureCurrentLocationPinned()
        save()
    }

    func moveLocation(fromIndex: Int, toIndex: Int) {
        guard fromIndex > 0, toIndex > 0,
              fromIndex < locations.count, toIndex < locations.count,
              !locations[fromIndex].isCurrentLocation,
              !locations[toIndex].isCurrentLocation else { return }
        locations.swapAt(fromIndex, toIndex)
        ensureCurrentLocationPinned()
        save()
    }

    // MARK: - Reordering (supports normal and filtered moves)
    func moveLocation(fromOffsets: IndexSet, toOffset: Int, within filtered: [SavedLocation]? = nil) {
        // Guard: current location at index 0 must never be moved or displaced
        guard let filtered = filtered, filtered.count != locations.count else {
            var mutableOffsets = fromOffsets
            mutableOffsets.remove(0)
            guard !mutableOffsets.isEmpty else { return }

            let safeDestination = max(1, min(locations.count, toOffset))
            locations.move(fromOffsets: mutableOffsets, toOffset: safeDestination)
            ensureCurrentLocationPinned()
            save()
            return
        }

        // Filtered move
        guard let fromFilteredIdx = fromOffsets.first, fromFilteredIdx < filtered.count else { return }
        let itemToMove = filtered[fromFilteredIdx]
        guard !itemToMove.isCurrentLocation else { return }

        guard let sourceActualIdx = locations.firstIndex(where: { $0.id == itemToMove.id }) else { return }

        let targetActualIdx: Int
        if toOffset >= filtered.count {
            guard let lastFiltered = filtered.last,
                  let lastActual = locations.firstIndex(where: { $0.id == lastFiltered.id }) else { return }
            targetActualIdx = lastActual + 1
        } else {
            let destFiltered = filtered[toOffset]
            guard let destActual = locations.firstIndex(where: { $0.id == destFiltered.id }) else { return }
            targetActualIdx = destActual
        }

        let safeTarget = max(1, min(locations.count, targetActualIdx))
        locations.remove(at: sourceActualIdx)
        let insertIdx = (safeTarget > sourceActualIdx) ? safeTarget - 1 : safeTarget
        locations.insert(itemToMove, at: max(1, min(locations.count, insertIdx)))
        ensureCurrentLocationPinned()
        save()
    }

    func updateCurrentLocationHeader(cityName: String, subtitle: String) {
        guard !locations.isEmpty, locations[0].isCurrentLocation else { return }
        guard locations[0].cityName != cityName || locations[0].regionName != subtitle else { return }
        locations[0] = SavedLocation(
            id: locations[0].id,
            cityName: cityName,
            regionName: subtitle,
            condition: "Live",
            isCurrentLocation: true
        )
        save()
    }

    private func ensureCurrentLocationPinned() {
        if let currentIdx = locations.firstIndex(where: { $0.isCurrentLocation }) {
            if currentIdx != 0 {
                let current = locations.remove(at: currentIdx)
                locations.insert(current, at: 0)
            }
        } else {
            locations.insert(Self.defaultCurrentLocation, at: 0)
        }
    }

    private func load() {
        do {
            let saved = try store.loadLocations()
            if !saved.isEmpty {
                self.locations = saved
            } else {
                self.locations = Self.defaultLocations
                save()
            }
        } catch {
            logger.error("Failed to load locations from store: \(error.localizedDescription)")
            let fallback = "Storage is unavailable. Saved locations cannot be stored permanently."
            self.saveErrorMessage = (error as? LocalizedError)?.errorDescription ?? fallback
        }

        ensureCurrentLocationPinned()

        if let savedId = store.loadSelectedLocationId() {
            self.selectedLocationId = savedId
        }

        let spotlightDefaults = (defaults == .standard) ? AppGroup.defaults : defaults
        if spotlightDefaults.object(forKey: AppGroup.spotlightEnabledKey) as? Bool ?? true {
            SpotlightService.shared.indexSavedLocations(locations)
        }
    }

    private func save() {
        do {
            try store.saveLocations(locations)
            saveErrorMessage = nil
        } catch {
            logger.error("Failed to persist saved locations: \(error.localizedDescription)")
            saveErrorMessage = (error as? LocalizedError)?.errorDescription ?? "Unable to save locations changes. Please try again."
        }
        store.saveSelectedLocationId(selectedLocationId)
        let spotlightDefaults = (defaults == .standard) ? AppGroup.defaults : defaults
        if spotlightDefaults.object(forKey: AppGroup.spotlightEnabledKey) as? Bool ?? true {
            SpotlightService.shared.indexSavedLocations(locations)
        }
    }

    nonisolated static var defaultCurrentLocation: SavedLocation {
        SavedLocation(cityName: "Current location", regionName: "GPS location", condition: "Live", isCurrentLocation: true)
    }

    nonisolated static var defaultLocations: [SavedLocation] {
        [defaultCurrentLocation]
    }
}

private extension Array {
    mutating func move(fromOffsets offsets: IndexSet, toOffset destination: Int) {
        let sortedOffsets = offsets.sorted().filter { $0 >= 0 && $0 < count }
        guard !sortedOffsets.isEmpty else { return }
        let itemsToMove = sortedOffsets.map { self[$0] }
        for index in sortedOffsets.reversed() {
            self.remove(at: index)
        }
        let adjustedDestination = destination - offsets.filter { $0 < destination }.count
        let clampedDestination = Swift.max(0, Swift.min(self.count, adjustedDestination))
        self.insert(contentsOf: itemsToMove, at: clampedDestination)
    }
}
