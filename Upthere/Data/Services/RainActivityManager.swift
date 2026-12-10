import Foundation
import ActivityKit
import OSLog

@MainActor
public protocol RainActivityUpdating: Sendable {
    func updateOnForegroundRefresh(
        hourly: [HourlyWeather],
        city: String?
    ) async
}

@MainActor
final class RainActivityManager: RainActivityUpdating {
    static let shared = RainActivityManager()

    private let logger = Logger(subsystem: "com.vedanshi.upthereapp", category: "RainActivityManager")
    private let insightEngine = InsightEngine()

    init() {}

    /// Checks if Live Activities are enabled and if an active rain activity exists
    var hasActiveActivity: Bool {
        !Activity<RainStartActivityAttributes>.activities.isEmpty
    }

    /// The first active rain activity if present
    var activeActivity: Activity<RainStartActivityAttributes>? {
        Activity<RainStartActivityAttributes>.activities.first
    }

    /// Starts a RainStartActivity for the specified city and hourly forecast
    @discardableResult
    func startRainActivity(
        city: String,
        hourly: [HourlyWeather],
        now: Date = Date()
    ) async -> Bool {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            logger.info("Live Activities are not enabled by the user.")
            return false
        }

        guard let rainWindow = insightEngine.rainWindow(from: hourly),
              RainActivityStateCalculator.isRainWithinTwoHours(rainWindow: rainWindow, now: now),
              let calculation = RainActivityStateCalculator.calculateState(rainWindow: rainWindow, now: now),
              !calculation.isEnded else {
            logger.info("No active rain window within 2 hours to start activity for \(city).")
            return false
        }

        let attributes = RainStartActivityAttributes(city: city)
        let contentState = calculation.contentState
        let activityContent = ActivityContent(
            state: contentState,
            staleDate: calculation.endTime
        )

        do {
            let activity = try Activity<RainStartActivityAttributes>.request(
                attributes: attributes,
                content: activityContent,
                pushType: nil
            )
            await endAllRainActivities(dismissalPolicy: .immediate, excludingId: activity.id)
            logger.info("Successfully started RainStartActivity \(activity.id) for \(city).")
            return true
        } catch {
            logger.error("Failed to request Live Activity: \(error.localizedDescription)")
            return false
        }
    }

    /// Updates existing RainStartActivities on foreground refresh
    func updateOnForegroundRefresh(
        hourly: [HourlyWeather],
        city: String?
    ) async {
        await updateOnForegroundRefresh(hourly: hourly, city: city, now: Date())
    }

    /// Updates existing RainStartActivities on foreground refresh
    func updateOnForegroundRefresh(
        hourly: [HourlyWeather],
        city: String? = nil,
        now: Date = Date()
    ) async {
        let matchesCity: (Activity<RainStartActivityAttributes>) -> Bool = { activity in
            guard let city else { return true }
            return activity.attributes.city.caseInsensitiveCompare(city) == .orderedSame
        }
        guard Activity<RainStartActivityAttributes>.activities.contains(where: matchesCity) else { return }

        let rainWindow = insightEngine.rainWindow(from: hourly)
        guard let window = rainWindow,
              let calculation = RainActivityStateCalculator.calculateState(rainWindow: window, now: now),
              !calculation.isEnded else {
            // Rain window has passed or cleared — end matching activities
            logger.info("Rain window has passed or ended; ending matching live activities.")
            for activity in Activity<RainStartActivityAttributes>.activities where matchesCity(activity) {
                let finalContent = ActivityContent(state: activity.content.state, staleDate: nil)
                await activity.end(finalContent, dismissalPolicy: .immediate)
            }
            return
        }

        let contentState = calculation.contentState
        let updatedContent = ActivityContent(
            state: contentState,
            staleDate: calculation.endTime
        )

        for activity in Activity<RainStartActivityAttributes>.activities where matchesCity(activity) {
            await activity.update(updatedContent)
            logger.info("Updated RainStartActivity \(activity.id) with \(calculation.minutesUntilRain)m remaining.")
        }
    }

    /// Ends all active RainStartActivities
    func endAllRainActivities(
        dismissalPolicy: ActivityUIDismissalPolicy = .immediate,
        excludingId: String? = nil
    ) async {
        for activity in Activity<RainStartActivityAttributes>.activities where activity.id != excludingId {
            let finalContent = ActivityContent(state: activity.content.state, staleDate: nil)
            await activity.end(finalContent, dismissalPolicy: dismissalPolicy)
        }
    }
}
