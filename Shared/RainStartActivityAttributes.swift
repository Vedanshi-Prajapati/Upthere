import Foundation
import ActivityKit

public nonisolated struct RainStartActivityAttributes: ActivityAttributes, Sendable {
    public struct ContentState: Codable, Hashable, Sendable {
        public var minutesUntilRain: Int
        public var intensity: String
        public var endTime: Date
        public var rainStartTime: Date?

        public init(
            minutesUntilRain: Int,
            intensity: String,
            endTime: Date,
            rainStartTime: Date? = nil
        ) {
            self.minutesUntilRain = minutesUntilRain
            self.intensity = intensity
            self.endTime = endTime
            self.rainStartTime = rainStartTime
        }

        public var isPendingRain: Bool {
            if let rainStartTime {
                return rainStartTime > Date()
            }
            return minutesUntilRain > 0
        }
    }

    public var city: String

    public init(city: String) {
        self.city = city
    }
}
