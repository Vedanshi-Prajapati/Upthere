import Foundation

nonisolated enum RainStateCalculationStatus: Equatable, Sendable {
    case rainPending(minutesUntilRain: Int)
    case rainStarted
    case rainEnded
}

nonisolated struct RainStateCalculationResult: Equatable, Sendable {
    let status: RainStateCalculationStatus
    let minutesUntilRain: Int
    let intensity: String
    let endTime: Date
    let rainStartTime: Date?

    var isEnded: Bool {
        status == .rainEnded
    }

    var isRaining: Bool {
        status == .rainStarted
    }

    init(
        status: RainStateCalculationStatus,
        minutesUntilRain: Int,
        intensity: String,
        endTime: Date,
        rainStartTime: Date? = nil
    ) {
        self.status = status
        self.minutesUntilRain = minutesUntilRain
        self.intensity = intensity
        self.endTime = endTime
        self.rainStartTime = rainStartTime
    }

    var contentState: RainStartActivityAttributes.ContentState {
        RainStartActivityAttributes.ContentState(
            minutesUntilRain: minutesUntilRain,
            intensity: intensity,
            endTime: endTime,
            rainStartTime: rainStartTime
        )
    }
}

nonisolated struct RainActivityStateCalculator: Sendable {
    init() {}

    /// Formats intensity string from expected precipitation accumulation rather than probability.
    static func determineIntensity(peakProbability: Double = 0.0, totalPrecipitation: Double = 0.0) -> String {
        if totalPrecipitation >= 7.5 {
            return String(localized: "Heavy rain")
        } else if totalPrecipitation >= 2.0 {
            return String(localized: "Moderate rain")
        } else {
            return String(localized: "Light rain")
        }
    }

    /// Evaluates whether rain starts within 2 hours or is currently active.
    static func isRainWithinTwoHours(
        rainWindow: InsightEngine.RainWindowResult?,
        now: Date = Date()
    ) -> Bool {
        guard let window = rainWindow else { return false }
        let diff = window.startDate.timeIntervalSince(now)
        if diff > 0 && diff <= 7200 {
            return true
        }
        if now >= window.startDate && now < window.endDate {
            return true
        }
        return false
    }

    /// Calculates state: minutes remaining, rain started, or rain ended.
    static func calculateState(
        rainWindow: InsightEngine.RainWindowResult?,
        now: Date = Date()
    ) -> RainStateCalculationResult? {
        guard let window = rainWindow else {
            return nil
        }

        let intensity = determineIntensity(
            peakProbability: window.peakProbability,
            totalPrecipitation: window.totalPrecipitationAmount
        )

        // 1. Rain ended: current time has passed end date
        if now >= window.endDate {
            return RainStateCalculationResult(
                status: .rainEnded,
                minutesUntilRain: 0,
                intensity: intensity,
                endTime: window.endDate,
                rainStartTime: window.startDate
            )
        }

        // 2. Rain started: current time is within [startDate, endDate)
        if now >= window.startDate {
            return RainStateCalculationResult(
                status: .rainStarted,
                minutesUntilRain: 0,
                intensity: intensity,
                endTime: window.endDate,
                rainStartTime: window.startDate
            )
        }

        // 3. Rain pending: minutes remaining until startDate
        let diffSeconds = window.startDate.timeIntervalSince(now)
        let minutes = max(1, Int(round(diffSeconds / 60.0)))
        return RainStateCalculationResult(
            status: .rainPending(minutesUntilRain: minutes),
            minutesUntilRain: minutes,
            intensity: intensity,
            endTime: window.endDate,
            rainStartTime: window.startDate
        )
    }
}
