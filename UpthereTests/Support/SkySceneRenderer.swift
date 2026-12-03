import CoreGraphics
import SwiftUI
@testable import Upthere

struct CompositedSceneMeasurement {
    let scene: SkyScene
    let sampledLuminance: Double
    let contrastRatio: Double
    let opacityCapped: Bool
}

enum CompositedSceneRenderer {
    static func renderAndMeasure(
        scene: SkyScene,
        size: CGSize = CGSize(width: 390, height: 844),
        capOpacityInTextArea: Bool = true
    ) -> CompositedSceneMeasurement {
        let width = Int(size.width)
        let height = Int(size.height)
        let colorSpace = CGColorSpaceCreateDeviceRGB()

        guard let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            fatalError("Could not create CGContext for scene rendering")
        }

        context.translateBy(x: 0, y: CGFloat(height))
        context.scaleBy(x: 1.0, y: -1.0)

        drawVerticalGradient(in: context, scene: scene, colorSpace: colorSpace, width: width, height: height)
        let opacityCapped = drawParticles(
            in: context,
            scene: scene,
            colorSpace: colorSpace,
            width: width,
            height: height,
            capOpacityInTextArea: capOpacityInTextArea
        )
        drawBottomScrim(in: context, colorSpace: colorSpace, width: width, height: height)

        let avgLuminance = sampleTextAreaLuminance(in: context, width: width, height: height)
        let contrast = (1.0 + 0.05) / (avgLuminance + 0.05)
        return CompositedSceneMeasurement(
            scene: scene,
            sampledLuminance: avgLuminance,
            contrastRatio: contrast,
            opacityCapped: opacityCapped
        )
    }

    private static func drawVerticalGradient(
        in context: CGContext,
        scene: SkyScene,
        colorSpace: CGColorSpace,
        width: Int,
        height: Int
    ) {
        let stops = scene.gradientStops
        let colors = [
            CGColor(srgbRed: CGFloat(stops.top.r), green: CGFloat(stops.top.g), blue: CGFloat(stops.top.b), alpha: 1.0),
            CGColor(srgbRed: CGFloat(stops.bottom.r), green: CGFloat(stops.bottom.g), blue: CGFloat(stops.bottom.b), alpha: 1.0)
        ] as CFArray
        if let gradient = CGGradient(colorsSpace: colorSpace, colors: colors, locations: [0.0, 1.0]) {
            context.drawLinearGradient(
                gradient,
                start: CGPoint(x: CGFloat(width) / 2.0, y: 0),
                end: CGPoint(x: CGFloat(width) / 2.0, y: CGFloat(height)),
                options: []
            )
        }
    }

    private static func drawParticles(
        in context: CGContext,
        scene: SkyScene,
        colorSpace: CGColorSpace,
        width: Int,
        height: Int,
        capOpacityInTextArea: Bool
    ) -> Bool {
        let particles = SkyParticleGenerator.generate(for: scene, seed: 42)
        switch scene {
        case .clearDay:
            drawClearDay(in: context, particles: particles, colorSpace: colorSpace, width: width, height: height)
            return false
        case .clearNight:
            context.setFillColor(CGColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 0.88))
            for star in particles {
                let cx = CGFloat(star.x) * CGFloat(width)
                let cy = CGFloat(star.y) * CGFloat(height)
                let r = CGFloat(star.size * 0.5)
                context.fillEllipse(in: CGRect(x: cx - r, y: cy - r, width: 2 * r, height: 2 * r))
            }
            return false
        case .cloudy, .partlyCloudy:
            return drawClouds(
                in: context, particles: particles, colorSpace: colorSpace,
                width: width, height: height, capOpacityInTextArea: capOpacityInTextArea
            )
        case .fog, .haze:
            drawFogBands(in: context, particles: particles, colorSpace: colorSpace, width: width, height: height)
            return false
        case .rain, .thunderstorm:
            drawRain(in: context, particles: particles, colorSpace: colorSpace, width: width, height: height)
            return false
        case .snow:
            return drawSnow(in: context, particles: particles, width: width, height: height, capOpacityInTextArea: capOpacityInTextArea)
        }
    }

    private static func drawClearDay(
        in context: CGContext,
        particles: [SkyParticle],
        colorSpace: CGColorSpace,
        width: Int,
        height: Int
    ) {
        let sunCenter = CGPoint(x: CGFloat(width) * 0.85, y: CGFloat(height) * 0.08)
        let glowRadius = CGFloat(width) * 0.30
        let glareColors = [
            CGColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 0.32),
            CGColor(srgbRed: 1.0, green: 0.95, blue: 0.80, alpha: 0.16),
            CGColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 0.0)
        ] as CFArray
        if let glareGrad = CGGradient(colorsSpace: colorSpace, colors: glareColors, locations: [0.0, 0.5, 1.0]) {
            context.drawRadialGradient(
                glareGrad,
                startCenter: sunCenter,
                startRadius: 0,
                endCenter: sunCenter,
                endRadius: glowRadius,
                options: []
            )
        }
        for (idx, ray) in particles.prefix(2).enumerated() {
            context.saveGState()
            context.setStrokeColor(CGColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 0.10))
            context.setLineWidth(CGFloat(ray.size))
            let angle = 2.15 + Double(idx) * 0.35
            let length = CGFloat(ray.length)
            context.move(to: sunCenter)
            context.addLine(to: CGPoint(x: sunCenter.x + cos(angle) * length, y: sunCenter.y + sin(angle) * length))
            context.strokePath()
            context.restoreGState()
        }
    }

    private static func drawClouds(
        in context: CGContext,
        particles: [SkyParticle],
        colorSpace: CGColorSpace,
        width: Int,
        height: Int,
        capOpacityInTextArea: Bool
    ) -> Bool {
        var opacityCapped = false
        for cloud in particles {
            let cloudW = CGFloat(cloud.size * 2.2)
            let cloudH = CGFloat(cloud.size * 0.9)
            let cx = CGFloat(cloud.x) * CGFloat(width)
            let cy = CGFloat(cloud.y) * CGFloat(height)
            let inTextArea = cx <= CGFloat(width) / 3.0 && cy <= CGFloat(height) / 3.0
            let alpha: CGFloat = (inTextArea && capOpacityInTextArea) ? 0.10 : 0.18
            if inTextArea && capOpacityInTextArea { opacityCapped = true }

            let colors = [
                CGColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: alpha),
                CGColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: alpha * 0.4),
                CGColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 0.0)
            ] as CFArray
            if let grad = CGGradient(colorsSpace: colorSpace, colors: colors, locations: [0.0, 0.5, 1.0]) {
                context.saveGState()
                context.addEllipse(in: CGRect(x: cx - cloudW / 2, y: cy - cloudH / 2, width: cloudW, height: cloudH))
                context.clip()
                let center = CGPoint(x: cx, y: cy)
                context.drawRadialGradient(grad, startCenter: center, startRadius: 0, endCenter: center, endRadius: cloudW / 2, options: [])
                context.restoreGState()
            }
        }
        return opacityCapped
    }

    private static func drawFogBands(
        in context: CGContext,
        particles: [SkyParticle],
        colorSpace: CGColorSpace,
        width: Int,
        height: Int
    ) {
        for band in particles {
            let bandH = CGFloat(band.size * 1.4)
            let cy = CGFloat(band.y) * CGFloat(height)
            let colors = [
                CGColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 0.0),
                CGColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 0.16),
                CGColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 0.0)
            ] as CFArray
            if let grad = CGGradient(colorsSpace: colorSpace, colors: colors, locations: [0.0, 0.5, 1.0]) {
                context.drawLinearGradient(
                    grad,
                    start: CGPoint(x: CGFloat(width) / 2.0, y: cy - bandH / 2),
                    end: CGPoint(x: CGFloat(width) / 2.0, y: cy + bandH / 2),
                    options: []
                )
            }
        }
    }

    private static func drawRain(
        in context: CGContext,
        particles: [SkyParticle],
        colorSpace: CGColorSpace,
        width: Int,
        height: Int
    ) {
        let topH = CGFloat(height) * 0.24
        let cloudColors = [
            CGColor(srgbRed: 0.0, green: 0.0, blue: 0.0, alpha: 0.18),
            CGColor(srgbRed: 0.0, green: 0.0, blue: 0.0, alpha: 0.12),
            CGColor(srgbRed: 0.0, green: 0.0, blue: 0.0, alpha: 0.0)
        ] as CFArray
        if let grad = CGGradient(colorsSpace: colorSpace, colors: cloudColors, locations: [0.0, 0.6, 1.0]) {
            context.drawLinearGradient(
                grad,
                start: CGPoint(x: CGFloat(width) / 2.0, y: 0),
                end: CGPoint(x: CGFloat(width) / 2.0, y: topH),
                options: []
            )
        }
        context.setStrokeColor(CGColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 0.58))
        context.setLineWidth(1.1)
        for rain in particles {
            let rx = CGFloat(rain.x) * CGFloat(width)
            let ry = CGFloat(rain.y) * CGFloat(height)
            context.move(to: CGPoint(x: rx, y: ry))
            context.addLine(to: CGPoint(x: rx + CGFloat(rain.length) * 0.20, y: ry + CGFloat(rain.length)))
            context.strokePath()
        }
    }

    private static func drawSnow(
        in context: CGContext,
        particles: [SkyParticle],
        width: Int,
        height: Int,
        capOpacityInTextArea: Bool
    ) -> Bool {
        var opacityCapped = false
        for flake in particles {
            let fx = CGFloat(flake.x) * CGFloat(width)
            let fy = CGFloat(flake.y) * CGFloat(height)
            let inTextArea = fx <= CGFloat(width) / 3.0 && fy <= CGFloat(height) / 3.0
            let alpha: CGFloat = (inTextArea && capOpacityInTextArea) ? 0.38 : 0.78
            if inTextArea && capOpacityInTextArea { opacityCapped = true }

            context.setFillColor(CGColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: alpha))
            let r = CGFloat(flake.size * 0.5)
            context.fillEllipse(in: CGRect(x: fx - r, y: fy - r, width: 2 * r, height: 2 * r))
        }
        return opacityCapped
    }

    private static func drawBottomScrim(
        in context: CGContext,
        colorSpace: CGColorSpace,
        width: Int,
        height: Int
    ) {
        let scrimColors = [
            CGColor(srgbRed: 0.0, green: 0.0, blue: 0.0, alpha: 0.0),
            CGColor(srgbRed: 0.0, green: 0.0, blue: 0.0, alpha: 0.15)
        ] as CFArray
        if let scrimGrad = CGGradient(colorsSpace: colorSpace, colors: scrimColors, locations: [0.0, 1.0]) {
            context.drawLinearGradient(
                scrimGrad,
                start: CGPoint(x: CGFloat(width) / 2.0, y: 0),
                end: CGPoint(x: CGFloat(width) / 2.0, y: CGFloat(height)),
                options: []
            )
        }
    }

    private static func sampleTextAreaLuminance(in context: CGContext, width: Int, height: Int) -> Double {
        let bytesPerRow = width * 4
        guard let pixelData = context.data else {
            fatalError("Context data unavailable")
        }
        let buffer = pixelData.bindMemory(to: UInt8.self, capacity: height * bytesPerRow)
        var sumLuminance = 0.0
        var pixelCount = 0

        for y in 0..<(height / 3) {
            let rowOffset = y * bytesPerRow
            for x in 0..<(width / 3) {
                let offset = rowOffset + x * 4
                let alpha = Double(buffer[offset + 3]) / 255.0
                guard alpha > 0 else { continue }
                let r = min(1.0, max(0.0, (Double(buffer[offset]) / 255.0) / alpha))
                let g = min(1.0, max(0.0, (Double(buffer[offset + 1]) / 255.0) / alpha))
                let b = min(1.0, max(0.0, (Double(buffer[offset + 2]) / 255.0) / alpha))
                sumLuminance += WCAGHelper.relativeLuminance(r: r, g: g, b: b)
                pixelCount += 1
            }
        }
        return pixelCount > 0 ? sumLuminance / Double(pixelCount) : 0.0
    }
}
