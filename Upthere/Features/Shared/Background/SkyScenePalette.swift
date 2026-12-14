import SwiftUI

// MARK: - Vector Scene Palette

public struct SkyScenePalette: Equatable, Sendable {
    public let skyTopHex: String
    public let skyBottomHex: String
    public let discHex: String
    public let discOpacity: Double
    public let ringHex: String
    public let ringOpacityScale: Double
    public let cloudHex: String
    public let cloudOpacity: Double
    public let showsExtraClouds: Bool
    public let showsMistBands: Bool
    public let showsNightStars: Bool
    public let showsPrecipitationMarks: Bool
    public let isSnowPrecipitation: Bool
    public let mountainLitHex: String
    public let mountainShadowHex: String
    public let snowLitHex: String
    public let snowShadowHex: String
    public let snowCapCoverage: Double
    public let topScrimOpacity: Double
    public let bottomScrimOpacity: Double

    public static func forScene(_ scene: SkyScene) -> SkyScenePalette {
        switch scene {
        case .clearDay:
            return clearDayPalette
        case .clearNight:
            return clearNightPalette
        case .partlyCloudy(let isDay):
            return isDay ? partlyCloudyDayPalette : partlyCloudyNightPalette
        case .cloudy:
            return cloudyPalette
        case .fog:
            return fogPalette
        case .haze:
            return hazePalette
        case .rain:
            return rainPalette
        case .thunderstorm:
            return thunderstormPalette
        case .snow:
            return snowPalette
        }
    }

    private static let clearDayPalette = SkyScenePalette(
        skyTopHex: "#3889C4", skyBottomHex: "#62B1E3",
        discHex: "#FBD14B", discOpacity: 1.0,
        ringHex: "#FFFFFF", ringOpacityScale: 1.0,
        cloudHex: "#FFFFFF", cloudOpacity: 0.14,
        showsExtraClouds: false, showsMistBands: false, showsNightStars: false,
        showsPrecipitationMarks: false, isSnowPrecipitation: false,
        mountainLitHex: "#4AA372", mountainShadowHex: "#337D57",
        snowLitHex: "#F2F0E4", snowShadowHex: "#D5DAD0",
        snowCapCoverage: 1.0, topScrimOpacity: 0.34, bottomScrimOpacity: 0.38
    )

    private static let clearNightPalette = SkyScenePalette(
        skyTopHex: "#0C1B36", skyBottomHex: "#1A3760",
        discHex: "#E3EDF7", discOpacity: 0.94,
        ringHex: "#BFD6ED", ringOpacityScale: 0.72,
        cloudHex: "#9BB9DB", cloudOpacity: 0.08,
        showsExtraClouds: false, showsMistBands: false, showsNightStars: true,
        showsPrecipitationMarks: false, isSnowPrecipitation: false,
        mountainLitHex: "#1D4657", mountainShadowHex: "#122E3D",
        snowLitHex: "#B8CCE0", snowShadowHex: "#8DA4BE",
        snowCapCoverage: 1.0, topScrimOpacity: 0.14, bottomScrimOpacity: 0.14
    )

    private static let partlyCloudyDayPalette = SkyScenePalette(
        skyTopHex: "#357BAE", skyBottomHex: "#5CA1CF",
        discHex: "#F8D264", discOpacity: 0.92,
        ringHex: "#FFFFFF", ringOpacityScale: 0.85,
        cloudHex: "#FFFFFF", cloudOpacity: 0.20,
        showsExtraClouds: true, showsMistBands: false, showsNightStars: false,
        showsPrecipitationMarks: false, isSnowPrecipitation: false,
        mountainLitHex: "#44936E", mountainShadowHex: "#2F7154",
        snowLitHex: "#EAECE6", snowShadowHex: "#C9D2CE",
        snowCapCoverage: 1.0, topScrimOpacity: 0.32, bottomScrimOpacity: 0.32
    )

    private static let partlyCloudyNightPalette = SkyScenePalette(
        skyTopHex: "#112440", skyBottomHex: "#23436E",
        discHex: "#CEDDEE", discOpacity: 0.85,
        ringHex: "#AEC5DF", ringOpacityScale: 0.65,
        cloudHex: "#8FB0D6", cloudOpacity: 0.14,
        showsExtraClouds: true, showsMistBands: false, showsNightStars: true,
        showsPrecipitationMarks: false, isSnowPrecipitation: false,
        mountainLitHex: "#1E4253", mountainShadowHex: "#132D3B",
        snowLitHex: "#A1B7CE", snowShadowHex: "#7A93AE",
        snowCapCoverage: 1.0, topScrimOpacity: 0.16, bottomScrimOpacity: 0.14
    )

    private static let cloudyPalette = SkyScenePalette(
        skyTopHex: "#395D7D", skyBottomHex: "#5D85A6",
        discHex: "#E3EEF7", discOpacity: 0.55,
        ringHex: "#E5F0F9", ringOpacityScale: 0.55,
        cloudHex: "#FFFFFF", cloudOpacity: 0.22,
        showsExtraClouds: true, showsMistBands: false, showsNightStars: false,
        showsPrecipitationMarks: false, isSnowPrecipitation: false,
        mountainLitHex: "#3C706B", mountainShadowHex: "#295251",
        snowLitHex: "#D8E2E6", snowShadowHex: "#B5C3CA",
        snowCapCoverage: 1.0, topScrimOpacity: 0.28, bottomScrimOpacity: 0.24
    )

    private static let fogPalette = SkyScenePalette(
        skyTopHex: "#335E6B", skyBottomHex: "#5D8B94",
        discHex: "#E4EFF0", discOpacity: 0.45,
        ringHex: "#E8F4F5", ringOpacityScale: 0.50,
        cloudHex: "#EBF5F7", cloudOpacity: 0.16,
        showsExtraClouds: false, showsMistBands: true, showsNightStars: false,
        showsPrecipitationMarks: false, isSnowPrecipitation: false,
        mountainLitHex: "#346468", mountainShadowHex: "#244A4F",
        snowLitHex: "#C7DBDD", snowShadowHex: "#A4BCC0",
        snowCapCoverage: 0.9, topScrimOpacity: 0.28, bottomScrimOpacity: 0.26
    )

    private static let hazePalette = SkyScenePalette(
        skyTopHex: "#3F647B", skyBottomHex: "#6D8DA1",
        discHex: "#F2DEC0", discOpacity: 0.65,
        ringHex: "#F7EBD6", ringOpacityScale: 0.60,
        cloudHex: "#F5ECE0", cloudOpacity: 0.15,
        showsExtraClouds: false, showsMistBands: true, showsNightStars: false,
        showsPrecipitationMarks: false, isSnowPrecipitation: false,
        mountainLitHex: "#466E64", mountainShadowHex: "#31514B",
        snowLitHex: "#E4DEC9", snowShadowHex: "#C5BFAE",
        snowCapCoverage: 0.95, topScrimOpacity: 0.30, bottomScrimOpacity: 0.28
    )

    private static let rainPalette = SkyScenePalette(
        skyTopHex: "#224363", skyBottomHex: "#3E6B91",
        discHex: "#C5DCF0", discOpacity: 0.35,
        ringHex: "#CFE3F5", ringOpacityScale: 0.42,
        cloudHex: "#DCEBF7", cloudOpacity: 0.16,
        showsExtraClouds: true, showsMistBands: false, showsNightStars: false,
        showsPrecipitationMarks: true, isSnowPrecipitation: false,
        mountainLitHex: "#27585E", mountainShadowHex: "#1A3E45",
        snowLitHex: "#BDD0DD", snowShadowHex: "#96AEBF",
        snowCapCoverage: 1.0, topScrimOpacity: 0.24, bottomScrimOpacity: 0.18
    )

    private static let thunderstormPalette = SkyScenePalette(
        skyTopHex: "#172C47", skyBottomHex: "#2E4D73",
        discHex: "#9DBAD9", discOpacity: 0.28,
        ringHex: "#B0CBE6", ringOpacityScale: 0.38,
        cloudHex: "#9EC0DF", cloudOpacity: 0.16,
        showsExtraClouds: true, showsMistBands: false, showsNightStars: false,
        showsPrecipitationMarks: true, isSnowPrecipitation: false,
        mountainLitHex: "#1E424D", mountainShadowHex: "#122B34",
        snowLitHex: "#94AAB9", snowShadowHex: "#718798",
        snowCapCoverage: 1.0, topScrimOpacity: 0.20, bottomScrimOpacity: 0.14
    )

    private static let snowPalette = SkyScenePalette(
        skyTopHex: "#356691", skyBottomHex: "#6297BF",
        discHex: "#F0F7FC", discOpacity: 0.65,
        ringHex: "#FFFFFF", ringOpacityScale: 0.68,
        cloudHex: "#FFFFFF", cloudOpacity: 0.18,
        showsExtraClouds: true, showsMistBands: false, showsNightStars: false,
        showsPrecipitationMarks: true, isSnowPrecipitation: true,
        mountainLitHex: "#3A6B82", mountainShadowHex: "#274F63",
        snowLitHex: "#F5FAFD", snowShadowHex: "#D5E5EE",
        snowCapCoverage: 1.28, topScrimOpacity: 0.30, bottomScrimOpacity: 0.32
    )
}
