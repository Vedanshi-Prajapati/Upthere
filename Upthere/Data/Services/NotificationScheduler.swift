import Foundation
import UserNotifications
import os

nonisolated enum NotificationAuthorizationStatus: Sendable, Equatable {
    case notDetermined
    case authorized
    case denied
}

nonisolated struct LocalNotificationRequest: Equatable, Sendable {
    let id: String
    let title: String
    let body: String
    let fireDate: Date?

    init(id: String, title: String, body: String, fireDate: Date? = nil) {
        self.id = id
        self.title = title
        self.body = body
        self.fireDate = fireDate
    }
}

typealias NotificationScheduling = NotificationSchedulerProtocol

nonisolated protocol NotificationSchedulerProtocol: AnyObject, Sendable {
    func requestAuthorization() async -> Bool
    func authorizationStatus() async -> NotificationAuthorizationStatus
    func schedule(_ request: LocalNotificationRequest) async throws
    func cancel(id: String) async
    func cancelAll() async
    func isAlertDelivered(id: String) -> Bool
    func markAlertDelivered(id: String)
    func handleWeatherRefresh(
        weather: Weather,
        rainAlertsEnabled: Bool,
        severeAlertsEnabled: Bool,
        now: Date
    ) async
}

extension NotificationSchedulerProtocol {
    func handleWeatherRefresh(
        weather: Weather,
        rainAlertsEnabled: Bool,
        severeAlertsEnabled: Bool,
        now: Date = Date()
    ) async {
        // 1. Rain alert handling: cancel stale scheduled notification unless deduplicating an immediate alert
        if rainAlertsEnabled,
           let rainWindow = InsightEngine().rainWindow(from: weather.hourlyForecast) {
            let timeUntilRain = rainWindow.startDate.timeIntervalSince(now)
            if timeUntilRain > 0 && timeUntilRain <= 2 * 3600 {
                let fireDate = rainWindow.startDate.addingTimeInterval(-15 * 60)
                let windowBucket = Int(rainWindow.startDate.timeIntervalSince1970 / 1800)
                let rainDeliveredKey = "\(NotificationScheduler.rainAlertId).\(weather.cityName.lowercased()).\(windowBucket)"

                if fireDate <= now && isAlertDelivered(id: rainDeliveredKey) {
                    // Already sent the immediate warning for this rain window; avoid duplicate notifications on refresh.
                } else {
                    await cancel(id: NotificationScheduler.rainAlertId)
                    let rainRequest = LocalNotificationRequest(
                        id: NotificationScheduler.rainAlertId,
                        title: String(localized: "Rain Expected Soon"),
                        body: String(localized: "Rain starting in \(weather.cityName) in about 15 minutes."),
                        fireDate: fireDate
                    )
                    do {
                        try await schedule(rainRequest)
                        if fireDate <= now {
                            markAlertDelivered(id: rainDeliveredKey)
                        }
                    } catch {
                        let logger = Logger(subsystem: "com.vedanshi.upthereapp", category: "Notifications")
                        logger.error("Failed to schedule rain notification: \(error.localizedDescription)")
                    }
                }
            } else {
                await cancel(id: NotificationScheduler.rainAlertId)
            }
        } else {
            await cancel(id: NotificationScheduler.rainAlertId)
        }

        // 2. Severe alert handling: immediate notification once per alert id
        if severeAlertsEnabled,
           let alert = weather.alert,
           !alert.isExpired,
           !isAlertDelivered(id: alert.id) {
            let severeRequest = LocalNotificationRequest(
                id: "\(NotificationScheduler.severeAlertIdPrefix)\(alert.id)",
                title: alert.title,
                body: alert.details ?? alert.validUntil,
                fireDate: nil
            )
            do {
                try await schedule(severeRequest)
                markAlertDelivered(id: alert.id)
            } catch {
                let logger = Logger(subsystem: "com.vedanshi.upthereapp", category: "Notifications")
                logger.error("Failed to schedule severe alert notification: \(error.localizedDescription)")
            }
        }
    }
}

/// Lock-protected notification scheduler coordinating local alerts across processes.
/// Invariant: Access to delivered alerts in UserDefaults is synchronized via `lock`.
nonisolated final class NotificationScheduler: NotificationSchedulerProtocol, @unchecked Sendable {
    static let shared = NotificationScheduler()

    static let rainAlertId = "upthere.notification.rain"
    static let severeAlertIdPrefix = "upthere.notification.severe."

    private let lock = NSLock()
    private let center: UNUserNotificationCenter
    private let defaults: UserDefaults
    private let deliveredAlertsKey = "upthere.notifications.delivered_alerts"

    init(
        center: UNUserNotificationCenter = .current(),
        defaults: UserDefaults = AppGroup.defaults
    ) {
        self.center = center
        self.defaults = defaults
    }

    func requestAuthorization() async -> Bool {
        do {
            let granted = try await center.requestAuthorization(options: [.alert, .sound, .badge])
            return granted
        } catch {
            let logger = Logger(subsystem: "com.vedanshi.upthereapp", category: "Notifications")
            logger.error("Failed to request notification authorization: \(error.localizedDescription)")
            return false
        }
    }

    func authorizationStatus() async -> NotificationAuthorizationStatus {
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return .authorized
        case .denied:
            return .denied
        case .notDetermined:
            fallthrough
        @unknown default:
            return .notDetermined
        }
    }

    func schedule(_ request: LocalNotificationRequest) async throws {
        let content = UNMutableNotificationContent()
        content.title = request.title
        content.body = request.body
        content.sound = .default

        let trigger: UNNotificationTrigger?
        if let fireDate = request.fireDate {
            let interval = fireDate.timeIntervalSinceNow
            if interval > 0 {
                trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
            } else {
                trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
            }
        } else {
            trigger = nil
        }

        let unRequest = UNNotificationRequest(identifier: request.id, content: content, trigger: trigger)
        try await center.add(unRequest)
    }

    func cancel(id: String) async {
        center.removePendingNotificationRequests(withIdentifiers: [id])
        center.removeDeliveredNotifications(withIdentifiers: [id])
    }

    func cancelAll() async {
        center.removeAllPendingNotificationRequests()
        center.removeAllDeliveredNotifications()
    }

    func isAlertDelivered(id: String) -> Bool {
        lock.withLock {
            let delivered = defaults.stringArray(forKey: deliveredAlertsKey) ?? []
            return delivered.contains(id)
        }
    }

    func markAlertDelivered(id: String) {
        lock.withLock {
            var delivered = defaults.stringArray(forKey: deliveredAlertsKey) ?? []
            if !delivered.contains(id) {
                delivered.append(id)
                if delivered.count > 50 {
                    delivered = Array(delivered.suffix(50))
                }
                defaults.set(delivered, forKey: deliveredAlertsKey)
            }
        }
    }
}



