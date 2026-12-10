import Foundation
import AppIntents

/// AppIntent to deep link into UpThere and display a specific location
struct OpenLocationIntent: AppIntent, OpenIntent {
    static let title: LocalizedStringResource = "Open Location in UpThere"
    static let description = IntentDescription("Open UpThere directly to a specific city's forecast.")
    static let openAppWhenRun: Bool = true

    @Parameter(title: "Target Location")
    var target: LocationEntity

    init() {}

    init(target: LocationEntity) {
        self.target = target
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        if target.id == "current" {
            SavedLocationsManager.shared.selectLocation(nil)
            return .result()
        }

        if let uuid = UUID(uuidString: target.id),
           let existing = SavedLocationsManager.shared.savedLocations.first(where: { $0.id == uuid }) {
            SavedLocationsManager.shared.selectLocation(existing)
            return .result()
        }

        let targetId = UUID(uuidString: target.id) ?? UUID()
        let saved = SavedLocation(
            id: targetId,
            cityName: target.name,
            regionName: target.region,
            condition: "Loading",
            isCurrentLocation: false,
            latitude: target.latitude,
            longitude: target.longitude
        )
        SavedLocationsManager.shared.selectLocation(saved)

        return .result()
    }
}
