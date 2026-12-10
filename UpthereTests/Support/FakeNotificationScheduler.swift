import Foundation
@testable import Upthere

/// Lock-protected test double for notification scheduling.
/// Invariant: All mutable state (call counts, scheduled requests, cancelled IDs, delivered alert IDs)
/// is synchronized via `lock` to ensure safe concurrent test assertions.
nonisolated final class FakeNotificationScheduler: NotificationSchedulerProtocol, @unchecked Sendable {
    private let lock = NSLock()
    private var _authorizationStatusToReturn: NotificationAuthorizationStatus = .authorized
    private var _requestAuthorizationResult: Bool = true
    private var _requestAuthorizationCallCount: Int = 0

    private var _scheduledRequests: [LocalNotificationRequest] = []
    private var _cancelledIds: [String] = []
    private var _deliveredAlertIds: Set<String> = []

    var authorizationStatusToReturn: NotificationAuthorizationStatus {
        get { lock.withLock { _authorizationStatusToReturn } }
        set { lock.withLock { _authorizationStatusToReturn = newValue } }
    }

    var requestAuthorizationResult: Bool {
        get { lock.withLock { _requestAuthorizationResult } }
        set { lock.withLock { _requestAuthorizationResult = newValue } }
    }

    var requestAuthorizationCallCount: Int {
        lock.withLock { _requestAuthorizationCallCount }
    }

    var scheduledRequests: [LocalNotificationRequest] {
        lock.withLock { _scheduledRequests }
    }

    var cancelledIds: [String] {
        lock.withLock { _cancelledIds }
    }

    var deliveredAlertIds: Set<String> {
        get { lock.withLock { _deliveredAlertIds } }
        set { lock.withLock { _deliveredAlertIds = newValue } }
    }

    init(
        authorizationStatus: NotificationAuthorizationStatus = .authorized,
        requestAuthorizationResult: Bool = true
    ) {
        self._authorizationStatusToReturn = authorizationStatus
        self._requestAuthorizationResult = requestAuthorizationResult
    }

    func requestAuthorization() async -> Bool {
        lock.withLock {
            _requestAuthorizationCallCount += 1
            if _requestAuthorizationResult {
                _authorizationStatusToReturn = .authorized
            } else {
                _authorizationStatusToReturn = .denied
            }
            return _requestAuthorizationResult
        }
    }

    func authorizationStatus() async -> NotificationAuthorizationStatus {
        lock.withLock { _authorizationStatusToReturn }
    }

    func schedule(_ request: LocalNotificationRequest) async throws {
        lock.withLock {
            _scheduledRequests.removeAll { $0.id == request.id }
            _scheduledRequests.append(request)
        }
    }

    func cancel(id: String) async {
        lock.withLock {
            _cancelledIds.append(id)
            _scheduledRequests.removeAll { $0.id == id }
        }
    }

    func cancelAll() async {
        lock.withLock {
            _scheduledRequests.removeAll()
        }
    }

    func isAlertDelivered(id: String) -> Bool {
        lock.withLock {
            _deliveredAlertIds.contains(id)
        }
    }

    func markAlertDelivered(id: String) {
        _ = lock.withLock {
            _deliveredAlertIds.insert(id)
        }
    }
}

