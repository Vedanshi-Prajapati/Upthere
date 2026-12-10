import Foundation
@testable import Upthere

/// Lock-protected fake writer for recording snapshot saves and reloads.
/// Invariant: Access to saved snapshots, reload count, and simulated error is synchronized via `lock`.
nonisolated final class FakeWidgetSnapshotWriter: WidgetSnapshotWriting, @unchecked Sendable {
    private let lock = NSLock()
    private var _savedSnapshots: [WidgetSnapshot] = []
    private var _reloadCount = 0
    private var _errorToThrow: Error?

    var savedSnapshots: [WidgetSnapshot] {
        get { lock.withLock { _savedSnapshots } }
        set { lock.withLock { _savedSnapshots = newValue } }
    }

    var reloadCount: Int {
        get { lock.withLock { _reloadCount } }
        set { lock.withLock { _reloadCount = newValue } }
    }

    var errorToThrow: Error? {
        get { lock.withLock { _errorToThrow } }
        set { lock.withLock { _errorToThrow = newValue } }
    }

    func save(_ snapshot: WidgetSnapshot) throws {
        try lock.withLock {
            if let error = _errorToThrow {
                throw error
            }
            _savedSnapshots.append(snapshot)
        }
    }

    func reloadAllTimelines() {
        lock.withLock {
            _reloadCount += 1
        }
    }
}

/// Lock-protected fake spotlight indexer recording indexed weather instances.
/// Invariant: Access to `indexedWeathers` is synchronized via `lock`.
final class FakeSpotlightIndexer: SpotlightIndexing, @unchecked Sendable {
    private let lock = NSLock()
    private var _indexedWeathers: [Weather] = []

    var indexedWeathers: [Weather] {
        get { lock.withLock { _indexedWeathers } }
        set { lock.withLock { _indexedWeathers = newValue } }
    }

    func indexWeather(_ weather: Weather) async {
        lock.withLock {
            _indexedWeathers.append(weather)
        }
    }
}

/// Lock-protected fake rain activity updater recording update calls.
/// Invariant: Access to `updateCalls` is synchronized via `lock`.
final class FakeRainActivityUpdater: RainActivityUpdating, @unchecked Sendable {
    private let lock = NSLock()
    private var _updateCalls: [(hourly: [HourlyWeather], city: String?)] = []

    var updateCalls: [(hourly: [HourlyWeather], city: String?)] {
        get { lock.withLock { _updateCalls } }
        set { lock.withLock { _updateCalls = newValue } }
    }

    func updateOnForegroundRefresh(hourly: [HourlyWeather], city: String?) async {
        lock.withLock {
            _updateCalls.append((hourly, city))
        }
    }
}

/// Lock-protected spy notification scheduler recording refresh and schedule calls.
/// Invariant: Access to recorded refresh calls and scheduled requests is synchronized via `lock`.
nonisolated final class SpyNotificationScheduler: NotificationScheduling, @unchecked Sendable {
    private let lock = NSLock()
    private var _handleRefreshCalls: [(weather: Weather, rainEnabled: Bool, severeEnabled: Bool, now: Date)] = []
    private var _scheduledRequests: [LocalNotificationRequest] = []

    var handleRefreshCalls: [(weather: Weather, rainEnabled: Bool, severeEnabled: Bool, now: Date)] {
        get { lock.withLock { _handleRefreshCalls } }
        set { lock.withLock { _handleRefreshCalls = newValue } }
    }

    var scheduledRequests: [LocalNotificationRequest] {
        get { lock.withLock { _scheduledRequests } }
        set { lock.withLock { _scheduledRequests = newValue } }
    }

    func requestAuthorization() async -> Bool { true }
    func authorizationStatus() async -> NotificationAuthorizationStatus { .authorized }
    func schedule(_ request: LocalNotificationRequest) async throws {
        lock.withLock {
            _scheduledRequests.append(request)
        }
    }
    func cancel(id: String) async {}
    func cancelAll() async {}
    func isAlertDelivered(id: String) -> Bool { false }
    func markAlertDelivered(id: String) {}

    func handleWeatherRefresh(
        weather: Weather,
        rainAlertsEnabled: Bool,
        severeAlertsEnabled: Bool,
        now: Date
    ) async {
        lock.withLock {
            _handleRefreshCalls.append((weather, rainAlertsEnabled, severeAlertsEnabled, now))
        }
    }
}

/// Lock-protected fake fetch metrics counter.
/// Invariant: Access to `recordFetchCount` is synchronized via `lock`.
final class FakeFetchMetrics: FetchMetrics, @unchecked Sendable {
    private let lock = NSLock()
    private var _recordFetchCount = 0

    var recordFetchCount: Int {
        get { lock.withLock { _recordFetchCount } }
        set { lock.withLock { _recordFetchCount = newValue } }
    }

    func recordWeatherFetch() {
        lock.withLock {
            _recordFetchCount += 1
        }
    }
}

