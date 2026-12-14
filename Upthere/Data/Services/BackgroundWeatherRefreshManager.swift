@preconcurrency import BackgroundTasks
import CoreLocation
import Foundation
import os

struct BackgroundRefreshRequest: Equatable, Sendable {
    let identifier: String
    let earliestBeginDate: Date?
}

@MainActor
protocol BackgroundTaskScheduling: AnyObject {
    func register(identifier: String, handler: @escaping @Sendable (BGAppRefreshTask) -> Void)
    func submit(_ request: BackgroundRefreshRequest) throws
}

@MainActor
final class SystemBackgroundTaskScheduler: BackgroundTaskScheduling {
    private var registeredIdentifiers: Set<String> = []

    func register(identifier: String, handler: @escaping @Sendable (BGAppRefreshTask) -> Void) {
        guard !registeredIdentifiers.contains(identifier) else { return }
        registeredIdentifiers.insert(identifier)
        BGTaskScheduler.shared.register(forTaskWithIdentifier: identifier, using: nil) { task in
            guard let refreshTask = task as? BGAppRefreshTask else {
                task.setTaskCompleted(success: false)
                return
            }
            handler(refreshTask)
        }
    }

    func submit(_ request: BackgroundRefreshRequest) throws {
        let taskRequest = BGAppRefreshTaskRequest(identifier: request.identifier)
        taskRequest.earliestBeginDate = request.earliestBeginDate
        try BGTaskScheduler.shared.submit(taskRequest)
    }
}

/// Coordinates periodic background weather refreshes via `BGAppRefreshTask` so
/// widgets, Live Activities, and local rain/severe alerts stay current while suspended.
@MainActor
final class BackgroundWeatherRefreshManager {
    static let taskIdentifier = "com.vedanshi.upthereapp.weatherRefresh"

    private let getWeatherUseCase: any GetWeatherUseCaseProtocol
    private let refreshCoordinator: any WeatherRefreshCoordinating
    private let locationsManager: SavedLocationsManager
    private let scheduler: any BackgroundTaskScheduling
    private let minimumInterval: TimeInterval
    private var hasRegistered = false
    private let logger = Logger(subsystem: "com.vedanshi.upthereapp", category: "BackgroundRefresh")

    init(
        getWeatherUseCase: any GetWeatherUseCaseProtocol,
        refreshCoordinator: any WeatherRefreshCoordinating,
        locationsManager: SavedLocationsManager,
        scheduler: (any BackgroundTaskScheduling)? = nil,
        minimumInterval: TimeInterval = 30 * 60
    ) {
        self.getWeatherUseCase = getWeatherUseCase
        self.refreshCoordinator = refreshCoordinator
        self.locationsManager = locationsManager
        self.scheduler = scheduler ?? SystemBackgroundTaskScheduler()
        self.minimumInterval = minimumInterval
    }

    func register() {
        guard !hasRegistered else { return }
        hasRegistered = true
        scheduler.register(identifier: Self.taskIdentifier) { [weak self] task in
            Task { @MainActor [weak self] in
                guard let self else {
                    task.setTaskCompleted(success: false)
                    return
                }
                self.handleBackgroundTask(task)
            }
        }
    }

    func scheduleNextRefresh(now: Date = Date()) {
        let request = BackgroundRefreshRequest(
            identifier: Self.taskIdentifier,
            earliestBeginDate: now.addingTimeInterval(minimumInterval)
        )
        do {
            try scheduler.submit(request)
            logger.debug("Scheduled background weather refresh for \(self.minimumInterval, privacy: .public)s from now.")
        } catch {
            logger.error("Failed to schedule background weather refresh: \(error.localizedDescription)")
        }
    }

    func handleBackgroundTask(_ task: BGAppRefreshTask) {
        scheduleNextRefresh()

        let work = Task { @MainActor [weak self] in
            guard let self else {
                task.setTaskCompleted(success: false)
                return
            }
            let success = await self.performRefresh()
            task.setTaskCompleted(success: success)
        }

        task.expirationHandler = {
            work.cancel()
        }
    }

    func performRefresh() async -> Bool {
        do {
            let weather: Weather
            let targetSaved = locationsManager.homeLocation ?? locationsManager.selectedLocation
            if let saved = targetSaved,
               !saved.isCurrentLocation,
               let latitude = saved.latitude,
               let longitude = saved.longitude {
                let coordinate = CLLocation(latitude: latitude, longitude: longitude)
                weather = try await getWeatherUseCase.execute(
                    for: coordinate,
                    cityName: saved.cityName,
                    subtitle: saved.regionName,
                    locationStatus: .savedCity
                )
            } else {
                weather = try await getWeatherUseCase.execute()
            }

            guard !Task.isCancelled else { return false }
            if !weather.locationStatus.isFallbackLocation {
                await refreshCoordinator.handleSuccessfulRefresh(weather)
            }
            return true
        } catch is CancellationError {
            logger.info("Background weather refresh was cancelled.")
            return false
        } catch {
            logger.error("Background weather refresh failed: \(error.localizedDescription)")
            return false
        }
    }
}

