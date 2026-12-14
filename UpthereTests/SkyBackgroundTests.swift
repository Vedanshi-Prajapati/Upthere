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

        #expect(SkyScene.from(condition: "Partly Cloudy", isDaylight: true) == .partlyCloudy(isDaylight: true))
        #expect(SkyScene.from(condition: "Partly Cloudy", isDaylight: false) == .partlyCloudy(isDaylight: false))
        #expect(SkyScene.from(condition: "Mostly Cloudy", isDaylight: true) == .partlyCloudy(isDaylight: true))
        #expect(SkyScene.from(condition: "Breezy", isDaylight: true) == .partlyCloudy(isDaylight: true))
        #expect(SkyScene.from(condition: "Windy", isDaylight: false) == .partlyCloudy(isDaylight: false))

        #expect(SkyScene.from(condition: "Cloudy", isDaylight: true) == .cloudy)
        #expect(SkyScene.from(condition: "Cloudy", isDaylight: false) == .cloudy)
        #expect(SkyScene.from(condition: "Overcast", isDaylight: true) == .cloudy)

        #expect(SkyScene.from(condition: "Fog", isDaylight: true) == .fog)
        #expect(SkyScene.from(condition: "Foggy", isDaylight: false) == .fog)
        #expect(SkyScene.from(condition: "Mist", isDaylight: true) == .fog)

        #expect(SkyScene.from(condition: "Haze", isDaylight: true) == .haze)
        #expect(SkyScene.from(condition: "Hazy", isDaylight: false) == .haze)
        #expect(SkyScene.from(condition: "Smoky", isDaylight: true) == .haze)
        #expect(SkyScene.from(condition: "Blowing Dust", isDaylight: true) == .haze)

        #expect(SkyScene.from(condition: "Rain", isDaylight: true) == .rain)
        #expect(SkyScene.from(condition: "Drizzle", isDaylight: false) == .rain)
        #expect(SkyScene.from(condition: "Heavy Rain", isDaylight: true) == .rain)
        #expect(SkyScene.from(condition: "Rain Showers", isDaylight: false) == .rain)

        #expect(SkyScene.from(condition: "Thunderstorm", isDaylight: true) == .thunderstorm)
        #expect(SkyScene.from(condition: "Severe Thunderstorm", isDaylight: false) == .thunderstorm)
        #expect(SkyScene.from(condition: "Isolated Thunderstorms", isDaylight: true) == .thunderstorm)
        #expect(SkyScene.from(condition: "Tropical Storm", isDaylight: true) == .thunderstorm)

        #expect(SkyScene.from(condition: "Snow", isDaylight: true) == .snow)
        #expect(SkyScene.from(condition: "Blizzard", isDaylight: false) == .snow)
        #expect(SkyScene.from(condition: "Flurries", isDaylight: true) == .snow)
        #expect(SkyScene.from(condition: "Sleet", isDaylight: false) == .snow)
        #expect(SkyScene.from(condition: "Hail", isDaylight: true) == .snow)
        #expect(SkyScene.from(condition: "Wintry Mix", isDaylight: true) == .snow)
    }

    // MARK: - 1. Gradient Stops Match Spec Hex Values

    @Test("Each scene's gradient stops match the flat vector sky palette")
    func testGradientStopsMatchHex() {
        let expectedHexes: [(scene: SkyScene, top: String, bottom: String)] = [
            (.clearDay, "#3889C4", "#62B1E3"),
            (.clearNight, "#0C1B36", "#1A3760"),
            (.partlyCloudy(isDaylight: true), "#357BAE", "#5CA1CF"),
            (.partlyCloudy(isDaylight: false), "#112440", "#23436E"),
            (.cloudy, "#395D7D", "#5D85A6"),
            (.fog, "#335E6B", "#5D8B94"),
            (.haze, "#3F647B", "#6D8DA1"),
            (.rain, "#224363", "#3E6B91"),
            (.thunderstorm, "#172C47", "#2E4D73"),
            (.snow, "#356691", "#6297BF")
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

    // MARK: - 2. Vector Landscape Peak & Palette Consistency

    @Test("All scenes define consistent three-peak vector geometry and non-zero ring scales")
    func testVectorGeometryAndPalettes() {
        let peaks = GeometricPeak.standardRange()
        #expect(peaks.count == 3, "Mountain range must contain 3 geometric peaks")

        for scene in SkyScene.allCases {
            let palette = scene.palette
            #expect(palette.ringOpacityScale > 0.0 && palette.ringOpacityScale <= 1.0)
            #expect(palette.discOpacity > 0.0 && palette.discOpacity <= 1.0)
            #expect(palette.cloudOpacity > 0.0 && palette.cloudOpacity <= 0.35)
        }
    }

    // MARK: - 3. Composited Contrast Gate Test for All 10 Scenes

    @Test("Composited contrast test for all scenes meets 4.5:1 body and 3:1 large text")
    func testCompositedContrastGate() {
        var summaryOutputs: [String] = []

        for scene in SkyScene.allCases {
            let measurement = CompositedSceneRenderer.renderAndMeasure(
                scene: scene,
                size: CGSize(width: 390, height: 844)
            )

            #expect(
                measurement.contrastRatio >= 4.5,
                "\(scene.displayName) contrast \(String(format: "%.2f", measurement.contrastRatio)):1 failed 4.5:1 body text requirement"
            )
            #expect(
                measurement.contrastRatio >= 3.0,
                "\(scene.displayName) contrast \(String(format: "%.2f", measurement.contrastRatio)):1 failed 3.0:1 large text requirement"
            )

            summaryOutputs.append(
                "\(scene.displayName): \(String(format: "%.2f", measurement.contrastRatio)):1"
            )
        }

        let logger = Logger(subsystem: "com.vedanshi.upthereapp", category: "SkyBackgroundTests")
        logger.info("=== COMPOSITED CONTRAST RATIO REPORT ===")
        for line in summaryOutputs {
            logger.info("\(line, privacy: .public)")
        }
    }
}
