import CoreGraphics
import SwiftUI
@testable import Upthere

struct CompositedSceneMeasurement {
    let scene: SkyScene
    let sampledLuminance: Double
    let contrastRatio: Double
}

enum CompositedSceneRenderer {
    static func renderAndMeasure(
        scene: SkyScene,
        size: CGSize = CGSize(width: 390, height: 844)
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
        drawVectorAccentElements(in: context, scene: scene, width: width, height: height)
        drawProtectiveScrim(in: context, palette: scene.palette, colorSpace: colorSpace, width: width, height: height)

        let avgLuminance = sampleTextAreaLuminance(in: context, width: width, height: height)
        let contrast = (1.0 + 0.05) / (avgLuminance + 0.05)
        return CompositedSceneMeasurement(
            scene: scene,
            sampledLuminance: avgLuminance,
            contrastRatio: contrast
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

    private static func drawVectorAccentElements(
        in context: CGContext,
        scene: SkyScene,
        width: Int,
        height: Int
    ) {
        let palette = scene.palette
        let cloudRGB = SkyScene.hexToRGB(palette.cloudHex)
        context.setFillColor(CGColor(
            srgbRed: CGFloat(cloudRGB.r),
            green: CGFloat(cloudRGB.g),
            blue: CGFloat(cloudRGB.b),
            alpha: CGFloat(palette.cloudOpacity * 0.92)
        ))
        let midLeftRect = CGRect(
            x: 0,
            y: CGFloat(height) * 0.326,
            width: CGFloat(width) * 0.36,
            height: CGFloat(height) * 0.078
        )
        context.fill(midLeftRect)

        let upperRightRect = CGRect(
            x: CGFloat(width) * 0.65,
            y: CGFloat(height) * 0.084,
            width: CGFloat(width) * 0.44,
            height: CGFloat(height) * 0.082
        )
        context.fill(upperRightRect)
    }

    private static func drawProtectiveScrim(
        in context: CGContext,
        palette: SkyScenePalette,
        colorSpace: CGColorSpace,
        width: Int,
        height: Int
    ) {
        let scrimColors = [
            CGColor(srgbRed: 0.0, green: 0.0, blue: 0.0, alpha: CGFloat(palette.topScrimOpacity)),
            CGColor(srgbRed: 0.0, green: 0.0, blue: 0.0, alpha: CGFloat(palette.topScrimOpacity * 0.38)),
            CGColor(srgbRed: 0.0, green: 0.0, blue: 0.0, alpha: 0.0),
            CGColor(srgbRed: 0.0, green: 0.0, blue: 0.0, alpha: 0.14)
        ] as CFArray
        if let scrimGrad = CGGradient(colorsSpace: colorSpace, colors: scrimColors, locations: [0.0, 0.26, 0.46, 1.0]) {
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
