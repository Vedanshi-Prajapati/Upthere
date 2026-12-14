import SwiftUI

// MARK: - SkyBackgroundView

public struct SkyBackgroundView: View {
    public let scene: SkyScene
    public let isPaused: Bool

    public init(scene: SkyScene, isPaused: Bool = false) {
        self.scene = scene
        self.isPaused = isPaused
    }

    public var body: some View {
        SkyVectorSceneView(scene: scene)
            .id(scene)
            .transition(.opacity)
            .animation(.easeInOut(duration: 0.6), value: scene)
            .ignoresSafeArea()
            .accessibilityHidden(true)
    }
}

// MARK: - SkyVectorSceneView

private struct SkyVectorSceneView: View {
    let scene: SkyScene

    var body: some View {
        let palette = scene.palette
        GeometryReader { proxy in
            let size = proxy.size
            ZStack {
                LinearGradient(
                    colors: scene.colors,
                    startPoint: .top,
                    endPoint: .bottom
                )

                if palette.showsNightStars {
                    nightStarsLayer(size: size)
                }

                cloudsLayer(palette: palette, size: size)

                if palette.showsMistBands {
                    mistLayer(palette: palette, size: size)
                }

                if palette.showsPrecipitationMarks {
                    precipitationLayer(palette: palette, size: size)
                }

                concentricGlowAndDiscLayer(palette: palette, size: size)

                GeometricMountainLandscapeView(palette: palette)

                protectiveContrastScrim(palette: palette)
            }
            .frame(width: size.width, height: size.height)
            .clipped()
        }
        .ignoresSafeArea()
    }

    // MARK: - Concentric Glow Rings + Celestial Disc

    @ViewBuilder
    private func concentricGlowAndDiscLayer(palette: SkyScenePalette, size: CGSize) -> some View {
        let unit = min(size.width, size.height)
        let center = CGPoint(x: size.width * 0.47, y: size.height * 0.812)
        let ringColor = SkyScene.color(fromHex: palette.ringHex)
        let discColor = SkyScene.color(fromHex: palette.discHex)
        let scale = palette.ringOpacityScale

        let ringMultipliers: [(diameterRatio: CGFloat, opacity: Double)] = [
            (0.84, 0.08 * scale),
            (0.61, 0.13 * scale),
            (0.40, 0.20 * scale)
        ]

        ForEach(Array(ringMultipliers.enumerated()), id: \.offset) { _, ring in
            Circle()
                .fill(ringColor.opacity(ring.opacity))
                .frame(width: unit * ring.diameterRatio, height: unit * ring.diameterRatio)
                .position(center)
        }

        Circle()
            .fill(discColor.opacity(palette.discOpacity))
            .frame(width: unit * 0.215, height: unit * 0.215)
            .position(center)
    }

    // MARK: - Flat Geometric Clouds

    @ViewBuilder
    private func cloudsLayer(palette: SkyScenePalette, size: CGSize) -> some View {
        let cloudColor = SkyScene.color(fromHex: palette.cloudHex)

        // Upper-right stepped geometric cloud (matches reference)
        GeometricCloudShape(mirrored: false)
            .fill(cloudColor.opacity(palette.cloudOpacity))
            .frame(width: size.width * 0.44, height: size.height * 0.082)
            .position(x: size.width * 0.87, y: size.height * 0.125)

        // Mid-left stepped geometric cloud (matches reference)
        GeometricCloudShape(mirrored: true)
            .fill(cloudColor.opacity(palette.cloudOpacity * 0.92))
            .frame(width: size.width * 0.42, height: size.height * 0.078)
            .position(x: size.width * 0.15, y: size.height * 0.365)

        if palette.showsExtraClouds {
            GeometricCloudShape(mirrored: false)
                .fill(cloudColor.opacity(palette.cloudOpacity * 0.72))
                .frame(width: size.width * 0.38, height: size.height * 0.072)
                .position(x: size.width * 0.68, y: size.height * 0.48)
        }
    }

    // MARK: - Mist Bands (Fog / Haze)

    @ViewBuilder
    private func mistLayer(palette: SkyScenePalette, size: CGSize) -> some View {
        let mistColor = SkyScene.color(fromHex: palette.cloudHex)
        GeometricMistBandShape()
            .fill(mistColor.opacity(palette.cloudOpacity * 0.72))
            .frame(width: size.width * 0.78, height: size.height * 0.036)
            .position(x: size.width * 0.62, y: size.height * 0.56)

        GeometricMistBandShape()
            .fill(mistColor.opacity(palette.cloudOpacity * 0.65))
            .frame(width: size.width * 0.82, height: size.height * 0.042)
            .position(x: size.width * 0.34, y: size.height * 0.67)
    }

    // MARK: - Minimal Static Night Stars

    @ViewBuilder
    private func nightStarsLayer(size: CGSize) -> some View {
        let starCoords: [(x: CGFloat, y: CGFloat, diameter: CGFloat, opacity: Double)] = [
            (0.72, 0.08, 2.2, 0.55), (0.86, 0.06, 2.8, 0.70), (0.62, 0.14, 2.0, 0.48),
            (0.91, 0.19, 2.4, 0.62), (0.76, 0.25, 2.6, 0.64), (0.54, 0.22, 2.0, 0.46),
            (0.18, 0.46, 2.4, 0.58), (0.39, 0.42, 2.2, 0.52), (0.67, 0.39, 2.6, 0.60),
            (0.84, 0.48, 2.0, 0.48), (0.28, 0.57, 2.5, 0.55), (0.58, 0.55, 2.2, 0.50),
            (0.12, 0.64, 2.0, 0.45), (0.79, 0.61, 2.4, 0.52)
        ]

        ForEach(Array(starCoords.enumerated()), id: \.offset) { _, star in
            Circle()
                .fill(Color.white.opacity(star.opacity))
                .frame(width: star.diameter, height: star.diameter)
                .position(x: size.width * star.x, y: size.height * star.y)
        }
    }

    // MARK: - Minimal Geometric Precipitation Marks

    @ViewBuilder
    private func precipitationLayer(palette: SkyScenePalette, size: CGSize) -> some View {
        let markCoords: [(x: CGFloat, y: CGFloat)] = [
            (0.68, 0.18), (0.78, 0.23), (0.88, 0.16), (0.73, 0.32), (0.85, 0.30),
            (0.14, 0.44), (0.26, 0.48), (0.42, 0.42), (0.58, 0.45), (0.74, 0.49),
            (0.90, 0.43), (0.18, 0.56), (0.34, 0.60), (0.51, 0.54), (0.66, 0.59),
            (0.82, 0.57), (0.23, 0.68), (0.46, 0.66)
        ]

        if palette.isSnowPrecipitation {
            ForEach(Array(markCoords.enumerated()), id: \.offset) { idx, pt in
                let d: CGFloat = idx.isMultiple(of: 2) ? 4.5 : 3.2
                Circle()
                    .fill(Color.white.opacity(0.44))
                    .frame(width: d, height: d)
                    .position(x: size.width * pt.x, y: size.height * pt.y)
            }
        } else {
            ForEach(Array(markCoords.enumerated()), id: \.offset) { _, pt in
                Capsule(style: .continuous)
                    .fill(Color.white.opacity(0.24))
                    .frame(width: 1.5, height: 14)
                    .rotationEffect(.degrees(14))
                    .position(x: size.width * pt.x, y: size.height * pt.y)
            }
        }
    }

    // MARK: - Protective Contrast Scrim

    private func protectiveContrastScrim(palette: SkyScenePalette) -> some View {
        LinearGradient(
            stops: [
                .init(color: Color.black.opacity(palette.topScrimOpacity), location: 0.0),
                .init(color: Color.black.opacity(palette.topScrimOpacity * 0.38), location: 0.26),
                .init(color: Color.clear, location: 0.46),
                .init(color: Color.black.opacity(0.14), location: 1.0)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }
}
