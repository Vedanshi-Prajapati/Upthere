import Testing
import SwiftUI
import os
@testable import Upthere

// MARK: - Sky Background Tests Suite

@Suite("Sky Background Tests")
struct SkyBackgroundTests {

    // MARK: - Condition Mapping

    @Test("SkyScene.from maps conditions accurately for day and night")
    func testSkySceneMapping() {
        // Clear / Sunny conditions
        #expect(SkyScene.from(condition: "Clear", isDaylight: true) == .clearDay)
        #expect(SkyScene.from(condition: "Clear", isDaylight: false) == .clearNight)
        #expect(SkyScene.from(condition: "Sunny", isDaylight: true) == .clearDay)
        #expect(SkyScene.from(condition: "Sunny", isDaylight: false) == .clearNight)
        #expect(SkyScene.from(condition: "Mostly Clear", isDaylight: true) == .clearDay)
        #expect(SkyScene.from(condition: "Hot", isDaylight: true) == .clearDay)
        #expect(SkyScene.from(condition: "", isDaylight: true) == .clearDay)
        #expect(SkyScene.from(condition: "", isDaylight: false) == .clearNight)
        #expect(SkyScene.from(condition: nil, isDaylight: true) == .clearDay)
        #expect(SkyScene.from(condition: nil, isDaylight: false) == .clearNight)

        // Partly cloudy
        #expect(SkyScene.from(condition: "Partly Cloudy", isDaylight: true) == .partlyCloudy(isDaylight: true))
        #expect(SkyScene.from(condition: "Partly Cloudy", isDaylight: false) == .partlyCloudy(isDaylight: false))
        #expect(SkyScene.from(condition: "Mostly Cloudy", isDaylight: true) == .partlyCloudy(isDaylight: true))
        #expect(SkyScene.from(condition: "Breezy", isDaylight: true) == .partlyCloudy(isDaylight: true))
        #expect(SkyScene.from(condition: "Windy", isDaylight: false) == .partlyCloudy(isDaylight: false))

        // Cloudy / Overcast
        #expect(SkyScene.from(condition: "Cloudy", isDaylight: true) == .cloudy)
        #expect(SkyScene.from(condition: "Cloudy", isDaylight: false) == .cloudy)
        #expect(SkyScene.from(condition: "Overcast", isDaylight: true) == .cloudy)

        // Fog / Mist
        #expect(SkyScene.from(condition: "Fog", isDaylight: true) == .fog)
        #expect(SkyScene.from(condition: "Foggy", isDaylight: false) == .fog)
        #expect(SkyScene.from(condition: "Mist", isDaylight: true) == .fog)

        // Haze / Smoke / Dust
        #expect(SkyScene.from(condition: "Haze", isDaylight: true) == .haze)
        #expect(SkyScene.from(condition: "Hazy", isDaylight: false) == .haze)
        #expect(SkyScene.from(condition: "Smoky", isDaylight: true) == .haze)
        #expect(SkyScene.from(condition: "Blowing Dust", isDaylight: true) == .haze)

        // Rain / Drizzle / Showers
        #expect(SkyScene.from(condition: "Rain", isDaylight: true) == .rain)
        #expect(SkyScene.from(condition: "Drizzle", isDaylight: false) == .rain)
        #expect(SkyScene.from(condition: "Heavy Rain", isDaylight: true) == .rain)
        #expect(SkyScene.from(condition: "Rain Showers", isDaylight: false) == .rain)

        // Thunderstorm / Storms
        #expect(SkyScene.from(condition: "Thunderstorm", isDaylight: true) == .thunderstorm)
        #expect(SkyScene.from(condition: "Severe Thunderstorm", isDaylight: false) == .thunderstorm)
        #expect(SkyScene.from(condition: "Isolated Thunderstorms", isDaylight: true) == .thunderstorm)
        #expect(SkyScene.from(condition: "Tropical Storm", isDaylight: true) == .thunderstorm)

        // Snow / Sleet / Blizzard
        #expect(SkyScene.from(condition: "Snow", isDaylight: true) == .snow)
        #expect(SkyScene.from(condition: "Blizzard", isDaylight: false) == .snow)
        #expect(SkyScene.from(condition: "Flurries", isDaylight: true) == .snow)
        #expect(SkyScene.from(condition: "Sleet", isDaylight: false) == .snow)
        #expect(SkyScene.from(condition: "Hail", isDaylight: true) == .snow)
        #expect(SkyScene.from(condition: "Wintry Mix", isDaylight: true) == .snow)
    }

    // MARK: - 1. Gradient Stops Match Hex Values Test

    @Test("Each scene's gradient stops match the exact spec hex values")
    func testGradientStopsMatchHex() {
        let expectedHexes: [(scene: SkyScene, top: String, bottom: String)] = [
            (.clearDay, "#1F4F78", "#3E7396"),
            (.clearNight, "#080F25", "#182641"),
            (.cloudy, "#3D5366", "#667784"),
            (.fog, "#405E61", "#647676"),
            (.rain, "#243748", "#465D70"),
            (.snow, "#40576D", "#637788"),
            (.partlyCloudy(isDaylight: true), "#3D5366", "#667784")
        ]

        for item in expectedHexes {
            #expect(item.scene.gradientHex.top == item.top, "Top hex mismatch for \(item.scene.displayName)")
            #expect(item.scene.gradientHex.bottom == item.bottom, "Bottom hex mismatch for \(item.scene.displayName)")

            let stops = item.scene.gradientStops
            let expectedTop = SkyScene.hexToRGB(item.top)
            let expectedBottom = SkyScene.hexToRGB(item.bottom)

            #expect(abs(stops.top.r - expectedTop.r) < 0.001)
            #expect(abs(stops.top.g - expectedTop.g) < 0.001)
            #expect(abs(stops.top.b - expectedTop.b) < 0.001)

            #expect(abs(stops.bottom.r - expectedBottom.r) < 0.001)
            #expect(abs(stops.bottom.g - expectedBottom.g) < 0.001)
            #expect(abs(stops.bottom.b - expectedBottom.b) < 0.001)
        }
    }

    // MARK: - 2. Opacity Ranges Match Spec Test

    @Test("Opacity ranges match the spec across multiple seeds")
    func testOpacityRangesMatchSpec() {
        for seed in [42, 100, 2024, 99999] as [UInt64] {
            // Clear night: 40 stars, twinkle opacity range 0.62 to 0.88
            let stars = SkyParticleGenerator.generate(for: .clearNight, seed: seed)
            for s in stars {
                #expect(s.opacity >= 0.62 && s.opacity <= 0.88, "Star opacity \(s.opacity) outside 0.62...0.88")
            }

            // Cloudy: 5 clouds, opacity range 0.10 to 0.18
            let clouds = SkyParticleGenerator.generate(for: .cloudy, seed: seed)
            for c in clouds {
                #expect(c.opacity >= 0.10 && c.opacity <= 0.18, "Cloud opacity \(c.opacity) outside 0.10...0.18")
            }

            // Fog: 3 bands, opacity range 0.10 to 0.16
            let fogBands = SkyParticleGenerator.generate(for: .fog, seed: seed)
            for f in fogBands {
                #expect(f.opacity >= 0.10 && f.opacity <= 0.16, "Fog band opacity \(f.opacity) outside 0.10...0.16")
            }

            // Rain: 60 streaks, opacity range 0.34 to 0.58
            let rainStreaks = SkyParticleGenerator.generate(for: .rain, seed: seed)
            for r in rainStreaks {
                #expect(r.opacity >= 0.34 && r.opacity <= 0.58, "Rain streak opacity \(r.opacity) outside 0.34...0.58")
            }

            // Snow: 50 dots, opacity range 0.38 to 0.78
            let snowDots = SkyParticleGenerator.generate(for: .snow, seed: seed)
            for sn in snowDots {
                #expect(sn.opacity >= 0.38 && sn.opacity <= 0.78, "Snow dot opacity \(sn.opacity) outside 0.38...0.78")
            }

            // Clear day: 2 rays, opacity 0.10
            let rays = SkyParticleGenerator.generate(for: .clearDay, seed: seed)
            for ray in rays {
                #expect(abs(ray.opacity - 0.10) < 0.001, "Ray opacity \(ray.opacity) must be 0.10")
            }
        }
    }

    // MARK: - 3. Particle Counts Test

    @Test("Particle counts match the exact spec (clear night 40, cloudy 5, fog 3, rain 60, snow 50)")
    func testParticleCountsMatchSpec() {
        #expect(SkyParticleGenerator.generate(for: .clearNight).count == 40, "Clear night must have 40 stars")
        #expect(SkyParticleGenerator.generate(for: .cloudy).count == 5, "Cloudy must have 5 clouds")
        #expect(SkyParticleGenerator.generate(for: .fog).count == 3, "Fog must have 3 bands")
        #expect(SkyParticleGenerator.generate(for: .rain).count == 60, "Rain must have 60 streaks")
        #expect(SkyParticleGenerator.generate(for: .snow).count == 50, "Snow must have 50 dots")
        #expect(SkyParticleGenerator.generate(for: .clearDay).count == 2, "Clear day must have 2 rays")
        #expect(SkyParticleGenerator.generate(for: .partlyCloudy(isDaylight: true)).count == 3, "Partly cloudy must have 3 clouds")
    }

    // MARK: - 4. Composited Contrast Gate Test for All Scenes

    @Test("Composited contrast test for all six scenes meets 4.5:1 body and 3:1 large text")
    func testCompositedContrastGate() {
        let scenesToTest: [SkyScene] = [
            .clearDay,
            .clearNight,
            .cloudy,
            .fog,
            .rain,
            .snow
        ]

        var summaryOutputs: [String] = []

        for scene in scenesToTest {
            let measurement = CompositedSceneRenderer.renderAndMeasure(
                scene: scene,
                size: CGSize(width: 390, height: 844),
                capOpacityInTextArea: true
            )

            // White text meets WCAG 4.5:1 (body) and 3:1 (large)
            #expect(
                measurement.contrastRatio >= 4.5,
                "\(scene.displayName) contrast \(String(format: "%.2f", measurement.contrastRatio)):1 failed 4.5:1 body text requirement"
            )
            #expect(
                measurement.contrastRatio >= 3.0,
                "\(scene.displayName) contrast \(String(format: "%.2f", measurement.contrastRatio)):1 failed 3.0:1 large text requirement"
            )

            let capNote = measurement.opacityCapped ? " (opacity capped in text area)" : ""
            summaryOutputs.append(
                "\(scene.displayName): \(String(format: "%.2f", measurement.contrastRatio)):1\(capNote)"
            )
        }

        let logger = Logger(subsystem: "com.vedanshi.upthereapp", category: "SkyBackgroundTests")
        logger.info("=== COMPOSITED CONTRAST RATIO REPORT ===")
        for line in summaryOutputs {
            logger.info("\(line, privacy: .public)")
        }
    }
}
