import SwiftUI

// MARK: - WeatherBackgroundView (Compatibility Adapter)

struct WeatherBackgroundView: View {
    let scene: SkyScene
    let isPaused: Bool

    init(scene: SkyScene, isPaused: Bool = false) {
        #if DEBUG
        self.scene = SkyScene.debugOverride ?? scene
        #else
        self.scene = scene
        #endif
        self.isPaused = isPaused
    }

    init(condition: String?, symbolName: String? = nil, isDaylight: Bool? = nil, isPaused: Bool = false) {
        #if DEBUG
        self.scene = SkyScene.debugOverride ?? SkyScene.from(condition: condition, symbolName: symbolName, isDaylight: isDaylight)
        #else
        self.scene = SkyScene.from(condition: condition, symbolName: symbolName, isDaylight: isDaylight)
        #endif
        self.isPaused = isPaused
    }

    var body: some View {
        SkyBackgroundView(scene: scene, isPaused: isPaused)
            .accessibilityIdentifier("sky-background")
    }
}
