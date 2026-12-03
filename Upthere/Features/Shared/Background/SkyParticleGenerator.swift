import Foundation

// MARK: - Seeded RNG (Linear Congruential Generator)

public struct SeededRNG: RandomNumberGenerator {
    private var state: UInt64

    public init(seed: UInt64 = 42) {
        self.state = seed != 0 ? seed : 0x4d595df4d0f33173
    }

    public mutating func next() -> UInt64 {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return state
    }

    public mutating func nextDouble(in range: ClosedRange<Double> = 0.0...1.0) -> Double {
        let value = Double(next() % 1_000_000) / 999_999.0
        return range.lowerBound + value * (range.upperBound - range.lowerBound)
    }
}

// MARK: - Particle Model

public struct SkyParticle: Equatable, Sendable {
    public let id: Int
    public let x: Double        // Normalized 0.0...1.0
    public let y: Double        // Normalized 0.0...1.0
    public let size: Double     // Dimensions in points (width/radius)
    public let speedX: Double   // Horizontal velocity
    public let speedY: Double   // Vertical velocity
    public let opacity: Double  // Base opacity
    public let phase: Double    // Periodic phase offset (radians)
    public let length: Double   // For line strokes (rain, rays)
}

// MARK: - Generator

public enum SkyParticleGenerator {
    public static func generate(for scene: SkyScene, seed: UInt64 = 42) -> [SkyParticle] {
        var rng = SeededRNG(seed: seed)
        let count = scene.expectedParticleCount

        switch scene {
        case .clearNight:
            return generateStars(count: count, rng: &rng)
        case .clearDay:
            return generateSunRays(count: count, rng: &rng)
        case .partlyCloudy:
            return generateClouds(count: count, baseY: 0.06, stepY: 0.18, rng: &rng)
        case .cloudy:
            return generateClouds(count: count, baseY: 0.05, stepY: 0.14, rng: &rng)
        case .fog, .haze:
            return generateFogBands(count: count, rng: &rng)
        case .rain, .thunderstorm:
            return generateRainStreaks(count: count, rng: &rng)
        case .snow:
            return generateSnowflakes(count: count, rng: &rng)
        }
    }

    private static func generateStars(count: Int, rng: inout SeededRNG) -> [SkyParticle] {
        (0..<count).map { i in
            SkyParticle(
                id: i,
                x: rng.nextDouble(in: 0.02...0.98),
                y: rng.nextDouble(in: 0.03...0.85),
                size: rng.nextDouble(in: 1.0...2.4),
                speedX: rng.nextDouble(in: -0.5...0.5),
                speedY: rng.nextDouble(in: -0.3...0.3),
                opacity: rng.nextDouble(in: 0.62...0.88),
                phase: rng.nextDouble(in: 0.0...(2 * .pi)),
                length: 0.0
            )
        }
    }

    private static func generateSunRays(count: Int, rng: inout SeededRNG) -> [SkyParticle] {
        (0..<count).map { i in
            SkyParticle(
                id: i,
                x: 0.85,
                y: 0.08,
                size: rng.nextDouble(in: 40...70),
                speedX: rng.nextDouble(in: 0.2...0.4),
                speedY: 0.0,
                opacity: 0.10,
                phase: Double(i) * (.pi / 2.0),
                length: rng.nextDouble(in: 340...480)
            )
        }
    }

    private static func generateClouds(
        count: Int,
        baseY: Double,
        stepY: Double,
        rng: inout SeededRNG
    ) -> [SkyParticle] {
        (0..<count).map { i in
            let (speedRange, sizeRange): (ClosedRange<Double>, ClosedRange<Double>) = {
                switch i % 3 {
                case 0: return (6.0...10.0, 180...240)
                case 1: return (10.0...16.0, 240...300)
                default: return (16.0...22.0, 300...380)
                }
            }()
            return SkyParticle(
                id: i,
                x: rng.nextDouble(in: 0.0...1.0),
                y: baseY + Double(i) * stepY + rng.nextDouble(in: -0.03...0.03),
                size: rng.nextDouble(in: sizeRange),
                speedX: rng.nextDouble(in: speedRange),
                speedY: 0.0,
                opacity: rng.nextDouble(in: 0.10...0.18),
                phase: rng.nextDouble(in: 0.0...(2 * .pi)),
                length: 0.0
            )
        }
    }

    private static func generateFogBands(count: Int, rng: inout SeededRNG) -> [SkyParticle] {
        (0..<count).map { i in
            SkyParticle(
                id: i,
                x: 0.5,
                y: 0.20 + Double(i) * 0.26,
                size: rng.nextDouble(in: 140...240),
                speedX: rng.nextDouble(in: 5.0...12.0),
                speedY: 0.0,
                opacity: rng.nextDouble(in: 0.10...0.16),
                phase: Double(i) * 1.5,
                length: 0.0
            )
        }
    }

    private static func generateRainStreaks(count: Int, rng: inout SeededRNG) -> [SkyParticle] {
        (0..<count).map { i in
            SkyParticle(
                id: i,
                x: rng.nextDouble(in: 0.0...1.0),
                y: rng.nextDouble(in: 0.0...1.0),
                size: rng.nextDouble(in: 0.8...1.4),
                speedX: 0.0,
                speedY: rng.nextDouble(in: 340...620),
                opacity: rng.nextDouble(in: 0.34...0.58),
                phase: rng.nextDouble(in: 0.0...(2 * .pi)),
                length: rng.nextDouble(in: 16...34)
            )
        }
    }

    private static func generateSnowflakes(count: Int, rng: inout SeededRNG) -> [SkyParticle] {
        (0..<count).map { i in
            SkyParticle(
                id: i,
                x: rng.nextDouble(in: 0.0...1.0),
                y: rng.nextDouble(in: 0.0...1.0),
                size: rng.nextDouble(in: 2.0...4.5),
                speedX: rng.nextDouble(in: 0.5...1.5),
                speedY: rng.nextDouble(in: 30...70),
                opacity: rng.nextDouble(in: 0.38...0.78),
                phase: rng.nextDouble(in: 0.0...(2 * .pi)),
                length: 0.0
            )
        }
    }
}
