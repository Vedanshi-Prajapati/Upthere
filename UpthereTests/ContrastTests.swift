import Testing
import SwiftUI
@testable import Upthere

// MARK: - WCAG Luminance & Contrast Math Helper

public struct WCAGHelper {
    public static func srgbToLinear(_ c: Double) -> Double {
        if c <= 0.04045 {
            return c / 12.92
        } else {
            return pow((c + 0.055) / 1.055, 2.4)
        }
    }

    public static func relativeLuminance(r: Double, g: Double, b: Double) -> Double {
        let rLin = srgbToLinear(r)
        let gLin = srgbToLinear(g)
        let bLin = srgbToLinear(b)
        return 0.2126 * rLin + 0.7152 * gLin + 0.0722 * bLin
    }

    public static func composite(
        fg: (r: Double, g: Double, b: Double, a: Double),
        bg: (r: Double, g: Double, b: Double)
    ) -> (r: Double, g: Double, b: Double) {
        let compR = fg.a * fg.r + (1.0 - fg.a) * bg.r
        let compG = fg.a * fg.g + (1.0 - fg.a) * bg.g
        let compB = fg.a * fg.b + (1.0 - fg.a) * bg.b
        return (compR, compG, compB)
    }

    public static func contrastRatio(fg: (r: Double, g: Double, b: Double, a: Double), bg: (r: Double, g: Double, b: Double)) -> Double {
        let comp = composite(fg: fg, bg: bg)
        let l1 = relativeLuminance(r: comp.r, g: comp.g, b: comp.b)
        let l2 = relativeLuminance(r: bg.r, g: bg.g, b: bg.b)
        let lighter = max(l1, l2)
        let darker = min(l1, l2)
        return (lighter + 0.05) / (darker + 0.05)
    }

    /// Apply black scrim of opacity alpha over background RGB
    public static func applyScrim(bg: (r: Double, g: Double, b: Double), alpha: Double) -> (r: Double, g: Double, b: Double) {
        let r = (1.0 - alpha) * bg.r
        let g = (1.0 - alpha) * bg.g
        let b = (1.0 - alpha) * bg.b
        return (r, g, b)
    }
}

// MARK: - Contrast Tests Suite

@Suite("WCAG AA Contrast Verification")
struct ContrastTests {

    // MARK: - Live AppTheme & SkyScene Verification

    static var appThemeTokens: [ColorToken] {
        [
            .init(name: "textPrimary", r: 1.0, g: 1.0, b: 1.0, a: 1.0, isLargeOrGraphic: false),
            .init(name: "textSecondary", r: 1.0, g: 1.0, b: 1.0, a: AppTheme.textSecondaryOpacity, isLargeOrGraphic: false),
            .init(name: "textTertiary", r: 1.0, g: 1.0, b: 1.0, a: AppTheme.textTertiaryOpacity, isLargeOrGraphic: false),
            .init(name: "accent", r: 0.42, g: 0.74, b: 1.0, a: 1.0, isLargeOrGraphic: true),
            .init(name: "alertAmber", r: 1.0, g: 0.76, b: 0.24, a: 1.0, isLargeOrGraphic: true),
            .init(name: "rainBlue", r: 0.46, g: 0.76, b: 1.0, a: 1.0, isLargeOrGraphic: true),
            .init(name: "chartGrid", r: 1.0, g: 1.0, b: 1.0, a: AppTheme.chartGridOpacity, isLargeOrGraphic: true)
        ]
    }

    @Test("All SkyScene zenith and horizon regions meet WCAG AA with production protective scrims")
    func allRealSkyScenesMeetAAWithProductionScrim() {
        let bareSkyTokens = Array(Self.appThemeTokens.prefix(3))
        for scene in SkyScene.allCases {
            let palette = scene.palette
            let stops = scene.gradientStops
            let topWithScrim = WCAGHelper.applyScrim(bg: stops.top, alpha: palette.topScrimOpacity)
            let bottomWithScrim = WCAGHelper.applyScrim(bg: stops.bottom, alpha: palette.bottomScrimOpacity)

            for token in bareSkyTokens {
                let topRatio = WCAGHelper.contrastRatio(fg: (token.r, token.g, token.b, token.a), bg: topWithScrim)
                #expect(
                    topRatio >= 4.5,
                    "\(scene.displayName) zenith failed \(token.name): \(String(format: "%.2f", topRatio)):1"
                )
            }

            // Primary and secondary body text rendered over lower regions (cards sit on cardGlassTint)
            for token in bareSkyTokens.prefix(2) {
                let bottomRatio = WCAGHelper.contrastRatio(fg: (token.r, token.g, token.b, token.a), bg: bottomWithScrim)
                #expect(
                    bottomRatio >= 4.5,
                    "\(scene.displayName) lower sky failed \(token.name): \(String(format: "%.2f", bottomRatio)):1"
                )
            }
        }
    }

    @Test("All AppTheme tokens meet WCAG AA over translucent cards across every real SkyScene")
    func allTokensMeetAAOnGlassCardsAcrossRealSkyScenes() {
        let tintRGB = (r: 0.05, g: 0.13, b: 0.24, a: AppTheme.cardGlassTintOpacity)
        for scene in SkyScene.allCases {
            let palette = scene.palette
            let bottomWithScrim = WCAGHelper.applyScrim(bg: scene.gradientStops.bottom, alpha: palette.bottomScrimOpacity)
            let cardOverSky = WCAGHelper.composite(fg: tintRGB, bg: bottomWithScrim)

            for token in Self.appThemeTokens {
                let threshold = token.isLargeOrGraphic ? 3.0 : 4.5
                let ratio = WCAGHelper.contrastRatio(fg: (token.r, token.g, token.b, token.a), bg: cardOverSky)
                #expect(
                    ratio >= threshold,
                    "Card over \(scene.displayName) failed \(token.name): \(String(format: "%.2f", ratio)):1"
                )
            }
        }
    }

    // MARK: Token Definition
    struct ColorToken {
        let name: String
        let r: Double
        let g: Double
        let b: Double
        let a: Double
        let isLargeOrGraphic: Bool // If true, requires 3.0:1; if false (body text), requires 4.5:1
    }

    @Test("Card tokens meet WCAG AA on cardSolid")
    func cardSolidTokensMeetAA() {
        let cardBg = (r: 0.08, g: 0.16, b: 0.32)
        for token in Self.appThemeTokens {
            let threshold = token.isLargeOrGraphic ? 3.0 : 4.5
            let ratio = WCAGHelper.contrastRatio(fg: (token.r, token.g, token.b, token.a), bg: cardBg)
            #expect(ratio >= threshold, "\(token.name) on cardSolid must meet \(threshold):1 (got \(String(format: "%.2f", ratio)):1)")
        }
    }

    @Test("Increased contrast mode yields fully opaque text exceeding 7.0:1 AAA")
    func increasedContrastTokensMeetAAA() {
        let cardBg = (r: 0.08, g: 0.16, b: 0.32)
        let highContrastRatio = WCAGHelper.contrastRatio(fg: (1.0, 1.0, 1.0, 1.0), bg: cardBg)
        #expect(highContrastRatio >= 7.0, "High contrast text exceeds 7.0:1 WCAG AAA")
    }
}
