@preconcurrency import BackgroundTasks
import CoreLocation
import Foundation
import Testing
@testable import Upthere

@MainActor
private final class FakeBackgroundTaskScheduler: BackgroundTaskScheduling {
    private(set) var registeredIdentifiers: [String] = []
    private(set) var submittedRequests: [BackgroundRefreshRequest] = []
    var submitError: Error?

    func register(identifier: String, handler: @escaping @Sendable (BGAppRefreshTask) -> Void) {
        registeredIdentifiers.append(identifier)
    }

    func submit(_ request: BackgroundRefreshRequest) throws {
        if let submitError { throw submitError }
        submittedRequests.append(request)
    }
}

private nonisolated final class InMemoryTestLocationStore: LocationStore, @unchecked Sendable {
    private let lock = NSLock()
    private var locations: [SavedLocation] = [SavedLocationsManager.defaultCurrentLocation]
    private var selectedId: UUID?

    func loadLocations() throws -> [SavedLocation] {
        lock.withLock { locations }
    }

    func saveLocations(_ locations: [SavedLocation]) throws {
        lock.withLock { self.locations = locations }
    }

    func loadSelectedLocationId() -> UUID? {
        lock.withLock { selectedId }
    }

    func saveSelectedLocationId(_ id: UUID?) {
        lock.withLock { selectedId = id }
    }
}

@MainActor
private final class SpyRefreshCoordinator: WeatherRefreshCoordinating {
    private(set) var refreshedWeathers: [Weather] = []

    func handleSuccessfulRefresh(_ weather: Weather) async {
        refreshedWeathers.append(weather)
    }
}

private final class SpyGetWeatherUseCase: GetWeatherUseCaseProtocol, @unchecked Sendable {
    var result: Result<Weather, Error>
    private(set) var executeCount = 0
    private(set) var executeForCityCalls: [(city: String, status: LocationStatus)] = []

    init(result: Result<Weather, Error>) {
        self.result = result
    }

    func execute() async throws -> Weather {
        executeCount += 1
        return try result.get()
    }

    func execute(for location: CLLocation, cityName: String, subtitle: String) async throws -> Weather {
        try await execute(for: location, cityName: cityName, subtitle: subtitle, locationStatus: .savedCity)
    }

    func execute(
        for location: CLLocation,
        cityName: String,
        subtitle: String,
        locationStatus: LocationStatus
    ) async throws -> Weather {
        executeForCityCalls.append((cityName, locationStatus))
        return try result.get()
    }
}

@Suite("BackgroundRefresh Tests")
struct BackgroundRefreshTests {
    private func makeIsolatedLocationsManager(selectedLocation: SavedLocation? = nil) -> SavedLocationsManager {
        let (defaults, _) = makeIsolatedDefaults()
        let manager = SavedLocationsManager(store: InMemoryTestLocationStore(), defaults: defaults)
        if let selectedLocation {
            manager.addLocation(selectedLocation)
            manager.selectLocation(selectedLocation)
        }
        return manager
    }

    @Test("scheduleNextRefresh submits BGAppRefreshTaskRequest with expected identifier and interval")
    @MainActor
    func scheduleNextRefreshSubmitsRequest() {
        let scheduler = FakeBackgroundTaskScheduler()
        let coordinator = SpyRefreshCoordinator()
        let weather = MockWeatherRepository.makeWeather(condition: "Clear", symbolName: "sun.max.fill")
        let useCase = SpyGetWeatherUseCase(result: .success(weather))
        let locationsManager = makeIsolatedLocationsManager()

        let manager = BackgroundWeatherRefreshManager(
            getWeatherUseCase: useCase,
            refreshCoordinator: coordinator,
            locationsManager: locationsManager,
            scheduler: scheduler,
            minimumInterval: 1800
        )

        let now = Date(timeIntervalSince1970: 1_700_000_000)
        manager.register()
        manager.scheduleNextRefresh(now: now)

        #expect(scheduler.registeredIdentifiers == [BackgroundWeatherRefreshManager.taskIdentifier])
        #expect(scheduler.submittedRequests.count == 1)
        #expect(scheduler.submittedRequests.first?.identifier == BackgroundWeatherRefreshManager.taskIdentifier)
        #expect(scheduler.submittedRequests.first?.earliestBeginDate == now.addingTimeInterval(1800))
    }

    @Test("performRefresh fetches current location weather and forwards to refresh coordinator")
    @MainActor
    func performRefreshCurrentLocationSuccess() async {
        let scheduler = FakeBackgroundTaskScheduler()
        let coordinator = SpyRefreshCoordinator()
        let expected = MockWeatherRepository.makeWeather(condition: "Clear", symbolName: "sun.max.fill")
        let useCase = SpyGetWeatherUseCase(result: .success(expected))
        let locationsManager = makeIsolatedLocationsManager()

        let manager = BackgroundWeatherRefreshManager(
            getWeatherUseCase: useCase,
            refreshCoordinator: coordinator,
            locationsManager: locationsManager,
            scheduler: scheduler
        )

        let success = await manager.performRefresh()

        #expect(success)
        #expect(useCase.executeCount == 1)
        #expect(useCase.executeForCityCalls.isEmpty)
        #expect(coordinator.refreshedWeathers.map(\.cityName) == [expected.cityName])
    }

    @Test("performRefresh fetches selected saved city with coordinates when selected")
    @MainActor
    func performRefreshSavedCitySuccess() async {
        let scheduler = FakeBackgroundTaskScheduler()
        let coordinator = SpyRefreshCoordinator()
        let expected = MockWeatherRepository.makeWeather(condition: "Rain", symbolName: "cloud.rain.fill")
        let useCase = SpyGetWeatherUseCase(result: .success(expected))
        let savedCity = SavedLocation(
            cityName: "Tokyo",
            regionName: "Japan",
            condition: "Clear",
            latitude: 35.6762,
            longitude: 139.6503
        )
        let locationsManager = makeIsolatedLocationsManager(selectedLocation: savedCity)

        let manager = BackgroundWeatherRefreshManager(
            getWeatherUseCase: useCase,
            refreshCoordinator: coordinator,
            locationsManager: locationsManager,
            scheduler: scheduler
        )

        let success = await manager.performRefresh()

        #expect(success)
        #expect(useCase.executeCount == 0)
        #expect(useCase.executeForCityCalls.count == 1)
        #expect(useCase.executeForCityCalls.first?.city == "Tokyo")
        #expect(useCase.executeForCityCalls.first?.status == .savedCity)
        #expect(coordinator.refreshedWeathers.map(\.cityName) == [expected.cityName])
    }

    @Test("performRefresh returns false on error without invoking coordinator")
    @MainActor
    func performRefreshFailure() async {
        let scheduler = FakeBackgroundTaskScheduler()
        let coordinator = SpyRefreshCoordinator()
        let useCase = SpyGetWeatherUseCase(result: .failure(WeatherServiceError.offline))
        let locationsManager = makeIsolatedLocationsManager()

        let manager = BackgroundWeatherRefreshManager(
            getWeatherUseCase: useCase,
            refreshCoordinator: coordinator,
            locationsManager: locationsManager,
            scheduler: scheduler
        )

        let success = await manager.performRefresh()

        #expect(!success)
        #expect(coordinator.refreshedWeathers.isEmpty)
    }
}
