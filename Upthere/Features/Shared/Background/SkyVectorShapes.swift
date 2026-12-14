import SwiftUI

// MARK: - Mountain Peak Model

struct GeometricPeak: Sendable {
    let apex: CGPoint
    let leftBase: CGPoint
    let ridgeBase: CGPoint
    let rightBase: CGPoint
    let leftSnowPoints: [CGPoint]
    let rightSnowPoints: [CGPoint]

    static func standardRange(capScale: Double = 1.0) -> [GeometricPeak] {
        // Order: far-right (back), center-right (mid), foreground-left (front)
        [
            farRightPeak(capScale: capScale),
            centerRightPeak(capScale: capScale),
            leftForegroundPeak(capScale: capScale)
        ]
    }

    private static func lerp(_ a: CGPoint, _ b: CGPoint, t: CGFloat) -> CGPoint {
        CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
    }

    private static func farRightPeak(capScale: Double) -> GeometricPeak {
        let apex = CGPoint(x: 0.835, y: 0.805)
        let leftBase = CGPoint(x: 0.630, y: 1.020)
        let ridgeBase = CGPoint(x: 0.832, y: 1.020)
        let rightBase = CGPoint(x: 1.060, y: 1.020)
        let s = CGFloat(min(1.32, max(0.8, capScale)))
        let leftSnow = [
            apex,
            lerp(apex, leftBase, t: 0.26 * s),
            lerp(apex, CGPoint(x: 0.77, y: 0.90), t: 0.38 * s),
            lerp(apex, ridgeBase, t: 0.21 * s)
        ]
        let rightSnow = [
            apex,
            lerp(apex, ridgeBase, t: 0.21 * s),
            lerp(apex, CGPoint(x: 0.89, y: 0.90), t: 0.42 * s),
            lerp(apex, rightBase, t: 0.25 * s)
        ]
        return GeometricPeak(
            apex: apex,
            leftBase: leftBase,
            ridgeBase: ridgeBase,
            rightBase: rightBase,
            leftSnowPoints: leftSnow,
            rightSnowPoints: rightSnow
        )
    }

    private static func centerRightPeak(capScale: Double) -> GeometricPeak {
        let apex = CGPoint(x: 0.652, y: 0.742)
        let leftBase = CGPoint(x: 0.310, y: 1.020)
        let ridgeBase = CGPoint(x: 0.642, y: 1.020)
        let rightBase = CGPoint(x: 0.960, y: 1.020)
        let s = CGFloat(min(1.32, max(0.8, capScale)))
        let leftSnow = [
            apex,
            lerp(apex, leftBase, t: 0.25 * s),
            lerp(apex, CGPoint(x: 0.56, y: 0.89), t: 0.38 * s),
            lerp(apex, CGPoint(x: 0.61, y: 0.91), t: 0.42 * s),
            lerp(apex, ridgeBase, t: 0.22 * s)
        ]
        let rightSnow = [
            apex,
            lerp(apex, ridgeBase, t: 0.22 * s),
            lerp(apex, CGPoint(x: 0.69, y: 0.92), t: 0.44 * s),
            lerp(apex, CGPoint(x: 0.74, y: 0.88), t: 0.36 * s),
            lerp(apex, rightBase, t: 0.24 * s)
        ]
        return GeometricPeak(
            apex: apex,
            leftBase: leftBase,
            ridgeBase: ridgeBase,
            rightBase: rightBase,
            leftSnowPoints: leftSnow,
            rightSnowPoints: rightSnow
        )
    }

    private static func leftForegroundPeak(capScale: Double) -> GeometricPeak {
        let apex = CGPoint(x: 0.318, y: 0.778)
        let leftBase = CGPoint(x: -0.080, y: 1.020)
        let ridgeBase = CGPoint(x: 0.324, y: 1.020)
        let rightBase = CGPoint(x: 0.660, y: 1.020)
        let s = CGFloat(min(1.32, max(0.8, capScale)))
        let leftSnow = [
            apex,
            lerp(apex, leftBase, t: 0.28 * s),
            lerp(apex, CGPoint(x: 0.16, y: 0.90), t: 0.42 * s),
            lerp(apex, CGPoint(x: 0.25, y: 0.92), t: 0.45 * s),
            lerp(apex, ridgeBase, t: 0.31 * s)
        ]
        let rightSnow = [
            apex,
            lerp(apex, ridgeBase, t: 0.31 * s),
            lerp(apex, CGPoint(x: 0.38, y: 0.92), t: 0.45 * s),
            lerp(apex, CGPoint(x: 0.45, y: 0.90), t: 0.39 * s),
            lerp(apex, rightBase, t: 0.27 * s)
        ]
        return GeometricPeak(
            apex: apex,
            leftBase: leftBase,
            ridgeBase: ridgeBase,
            rightBase: rightBase,
            leftSnowPoints: leftSnow,
            rightSnowPoints: rightSnow
        )
    }
}

// MARK: - Normalized Polygon Vector Shape

nonisolated struct NormalizedPolygonShape: Shape {
    let points: [CGPoint]

    func path(in rect: CGRect) -> Path {
        var path = Path()
        guard let first = points.first else { return path }
        path.move(to: CGPoint(x: first.x * rect.width, y: first.y * rect.height))
        for point in points.dropFirst() {
            path.addLine(to: CGPoint(x: point.x * rect.width, y: point.y * rect.height))
        }
        path.closeSubpath()
        return path
    }
}

// MARK: - Flat-Bottomed Geometric Cloud Shape

nonisolated struct GeometricCloudShape: Shape {
    let mirrored: Bool

    init(mirrored: Bool = false) {
        self.mirrored = mirrored
    }

    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var path = Path()

        let baseY = h * 0.96
        let startX: CGFloat = mirrored ? w : 0
        let dir: CGFloat = mirrored ? -1 : 1

        func x(_ fraction: CGFloat) -> CGFloat {
            startX + dir * fraction * w
        }

        path.move(to: CGPoint(x: x(0.02), y: baseY))
        path.addQuadCurve(
            to: CGPoint(x: x(0.14), y: h * 0.62),
            control: CGPoint(x: x(0.01), y: h * 0.66)
        )
        path.addQuadCurve(
            to: CGPoint(x: x(0.32), y: h * 0.42),
            control: CGPoint(x: x(0.18), y: h * 0.42)
        )
        path.addQuadCurve(
            to: CGPoint(x: x(0.62), y: h * 0.14),
            control: CGPoint(x: x(0.42), y: h * 0.10)
        )
        path.addQuadCurve(
            to: CGPoint(x: x(0.86), y: h * 0.44),
            control: CGPoint(x: x(0.76), y: h * 0.16)
        )
        path.addQuadCurve(
            to: CGPoint(x: x(0.98), y: baseY),
            control: CGPoint(x: x(0.99), y: h * 0.56)
        )
        path.closeSubpath()
        return path
    }
}

// MARK: - Subtle Mist Pill Band Shape (Fog / Haze)

nonisolated struct GeometricMistBandShape: Shape {
    func path(in rect: CGRect) -> Path {
        Path(roundedRect: rect, cornerRadius: rect.height * 0.5, style: .continuous)
    }
}

// MARK: - Geometric Mountain Landscape Layer

struct GeometricMountainLandscapeView: View {
    let palette: SkyScenePalette

    var body: some View {
        let peaks = GeometricPeak.standardRange(capScale: palette.snowCapCoverage)
        let mountainLit = SkyScene.color(fromHex: palette.mountainLitHex)
        let mountainShadow = SkyScene.color(fromHex: palette.mountainShadowHex)
        let snowLit = SkyScene.color(fromHex: palette.snowLitHex)
        let snowShadow = SkyScene.color(fromHex: palette.snowShadowHex)

        ZStack {
            ForEach(Array(peaks.enumerated()), id: \.offset) { _, peak in
                NormalizedPolygonShape(points: [peak.apex, peak.leftBase, peak.ridgeBase])
                    .fill(mountainLit)
                NormalizedPolygonShape(points: [peak.apex, peak.ridgeBase, peak.rightBase])
                    .fill(mountainShadow)
                NormalizedPolygonShape(points: peak.leftSnowPoints)
                    .fill(snowLit)
                NormalizedPolygonShape(points: peak.rightSnowPoints)
                    .fill(snowShadow)
            }
        }
    }
}
