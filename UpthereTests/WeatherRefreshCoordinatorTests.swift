import Testing
import Foundation
import CoreLocation
@testable import Upthere

private final class FirstSlowSecondFastRepository: WeatherRepository, @unchecked Sendable {
    private let lock = NSLock()
    private var _callCount = 0

    func fetchCurrentWeather() async throws -> Weather {
        let count = lock.withLock { () -> Int in
            _callCount += 1
            return _callCount
        }
        if count == 1 {
            try await Task.sleep(nanoseconds: 200_000_000)
            return MockWeatherRepository.makeGhaziabadWeather().withCityName("Stale City")
        }
        return MockWeatherRepository.makeGhaziabadWeather().withCityName("Fresh City")
    }

    func fetchWeather(
        for location: CLLocation,
        cityName: String,
        locationSubtitle: String
    ) async throws -> Weather {
        try await fetchCurrentWeather()
    }
}

// MARK: - Test Suite

@Suite("WeatherRefreshCoordinator Tests")
@MainActor
struct WeatherRefreshCoordinatorTests {

    @Test("Coordinator runs all side effects once per refresh through HomeViewModel")
    func coordinatorRunsAllSideEffectsOncePerRefresh() async {
        let (mockDefaults, suiteName) = makeIsolatedDefaults()
        defer { mockDefaults.removePersistentDomain(forName: suiteName) }

        let writer = FakeWidgetSnapshotWriter()
        let indexer = FakeSpotlightIndexer()
        let rainUpdater = FakeRainActivityUpdater()
        let scheduler = SpyNotificationScheduler()
        let metrics = FakeFetchMetrics()

        let coordinator = WeatherRefreshCoordinator(
            widgetSnapshotWriter: writer,
            spotlightIndexer: indexer,
            rainActivityUpdater: rainUpdater,
            notificationScheduler: scheduler,
            fetchMetrics: metrics,
            defaults: mockDefaults
        )

        let repo = MockWeatherRepository(delayNanoseconds: 0)
        let useCase = GetWeatherUseCase(repository: repo)
        let locManager = SavedLocationsManager(defaults: mockDefaults)

        let vm = HomeViewModel(
            getWeatherUseCase: useCase,
            refreshCoordinator: coordinator,
            locationsManager: locManager,
            defaults: mockDefaults
        )

        await vm.loadWeather(force: true)

        #expect(writer.savedSnapshots.count == 1)
        #expect(writer.reloadCount == 1)
        #expect(indexer.indexedWeathers.count == 1)
        #expect(rainUpdater.updateCalls.count == 1)
        #expect(scheduler.handleRefreshCalls.count == 1)
        #expect(metrics.recordFetchCount == 1)
    }

    @Test("Coordinator handleSuccessfulRefresh runs all side effects once and logs widget error without throwing")
    func coordinatorHandlesSuccessfulRefreshDirectly() async {
        let (mockDefaults, suiteName) = makeIsolatedDefaults()
        defer { mockDefaults.removePersistentDomain(forName: suiteName) }

        let writer = FakeWidgetSnapshotWriter()
        writer.errorToThrow = NSError(domain: "test", code: -1, userInfo: nil)
        let indexer = FakeSpotlightIndexer()
        let rainUpdater = FakeRainActivityUpdater()
        let scheduler = SpyNotificationScheduler()
        let metrics = FakeFetchMetrics()

        let coordinator = WeatherRefreshCoordinator(
            widgetSnapshotWriter: writer,
            spotlightIndexer: indexer,
            rainActivityUpdater: rainUpdater,
            notificationScheduler: scheduler,
            fetchMetrics: metrics,
            defaults: mockDefaults
        )

        let weather = MockWeatherRepository.makeGhaziabadWeather()
        await coordinator.handleSuccessfulRefresh(weather)

        #expect(writer.savedSnapshots.isEmpty)
        #expect(writer.reloadCount == 1)
        #expect(indexer.indexedWeathers.count == 1)
        #expect(rainUpdater.updateCalls.count == 1)
        #expect(scheduler.handleRefreshCalls.count == 1)
        #expect(metrics.recordFetchCount == 1)
    }

    @Test("No coordinator side effects run when fetch fails")
    func noSideEffectsRunOnFailure() async {
        let (mockDefaults, suiteName) = makeIsolatedDefaults()
        defer { mockDefaults.removePersistentDomain(forName: suiteName) }

        let writer = FakeWidgetSnapshotWriter()
        let indexer = FakeSpotlightIndexer()
        let rainUpdater = FakeRainActivityUpdater()
        let scheduler = SpyNotificationScheduler()
        let metrics = FakeFetchMetrics()

        let coordinator = WeatherRefreshCoordinator(
            widgetSnapshotWriter: writer,
            spotlightIndexer: indexer,
            rainActivityUpdater: rainUpdater,
            notificationScheduler: scheduler,
            fetchMetrics: metrics,
            defaults: mockDefaults
        )

        let repo = MockWeatherRepository(shouldFail: true, delayNanoseconds: 0)
        let useCase = GetWeatherUseCase(repository: repo)
        let locManager = SavedLocationsManager(defaults: mockDefaults)

        let vm = HomeViewModel(
            getWeatherUseCase: useCase,
            refreshCoordinator: coordinator,
            locationsManager: locManager,
            defaults: mockDefaults
        )

        await vm.loadWeather(force: true)

        #expect(writer.savedSnapshots.isEmpty)
        #expect(writer.reloadCount == 0)
        #expect(indexer.indexedWeathers.isEmpty)
        #expect(rainUpdater.updateCalls.isEmpty)
        #expect(scheduler.handleRefreshCalls.isEmpty)
        #expect(metrics.recordFetchCount == 0)
    }

    @Test("No coordinator side effects run when load is cancelled")
    func noSideEffectsRunOnCancellation() async {
        let (mockDefaults, suiteName) = makeIsolatedDefaults()
        defer { mockDefaults.removePersistentDomain(forName: suiteName) }

        let writer = FakeWidgetSnapshotWriter()
        let indexer = FakeSpotlightIndexer()
        let rainUpdater = FakeRainActivityUpdater()
        let scheduler = SpyNotificationScheduler()
        let metrics = FakeFetchMetrics()

        let coordinator = WeatherRefreshCoordinator(
            widgetSnapshotWriter: writer,
            spotlightIndexer: indexer,
            rainActivityUpdater: rainUpdater,
            notificationScheduler: scheduler,
            fetchMetrics: metrics,
            defaults: mockDefaults
        )

        let repo = MockWeatherRepository(delayNanoseconds: 1_000_000_000)
        let useCase = GetWeatherUseCase(repository: repo)
        let locManager = SavedLocationsManager(defaults: mockDefaults)

        let vm = HomeViewModel(
            getWeatherUseCase: useCase,
            refreshCoordinator: coordinator,
            locationsManager: locManager,
            defaults: mockDefaults
        )

        let loadTask = Task {
            await vm.loadWeather(force: true)
        }
        try? await Task.sleep(nanoseconds: 20_000_000)
        vm.activeTask?.cancel()
        loadTask.cancel()
        await loadTask.value

        #expect(writer.savedSnapshots.isEmpty)
        #expect(writer.reloadCount == 0)
        #expect(indexer.indexedWeathers.isEmpty)
        #expect(rainUpdater.updateCalls.isEmpty)
        #expect(scheduler.handleRefreshCalls.isEmpty)
        #expect(metrics.recordFetchCount == 0)
    }

    @Test("No coordinator side effects run for a stale request id")
    func noSideEffectsRunForStaleRequestId() async {
        let (mockDefaults, suiteName) = makeIsolatedDefaults()
        defer { mockDefaults.removePersistentDomain(forName: suiteName) }

        let writer = FakeWidgetSnapshotWriter()
        let indexer = FakeSpotlightIndexer()
        let rainUpdater = FakeRainActivityUpdater()
        let scheduler = SpyNotificationScheduler()
        let metrics = FakeFetchMetrics()

        let coordinator = WeatherRefreshCoordinator(
            widgetSnapshotWriter: writer,
            spotlightIndexer: indexer,
            rainActivityUpdater: rainUpdater,
            notificationScheduler: scheduler,
            fetchMetrics: metrics,
            defaults: mockDefaults
        )

        let repo = FirstSlowSecondFastRepository()
        let useCase = GetWeatherUseCase(repository: repo)
        let locManager = SavedLocationsManager(defaults: mockDefaults)

        let vm = HomeViewModel(
            getWeatherUseCase: useCase,
            refreshCoordinator: coordinator,
            locationsManager: locManager,
            defaults: mockDefaults
        )

        // Launch slow first request
        let firstTask = Task {
            await vm.loadWeather(force: true)
        }

        // Brief delay to ensure first request is in flight
        try? await Task.sleep(nanoseconds: 30_000_000)

        // Launch second request which generates a newer latestRequestId and cancels the first
        await vm.loadWeather(force: true)
        await firstTask.value

        // Only the second request should have invoked the coordinator side effects
        #expect(writer.savedSnapshots.count == 1)
        #expect(writer.savedSnapshots.first?.city == "Fresh City")
        #expect(indexer.indexedWeathers.count == 1)
        #expect(indexer.indexedWeathers.first?.cityName == "Fresh City")
        #expect(metrics.recordFetchCount == 1)
    }

    @Test("Spotlight indexing is skipped when spotlightEnabledKey is false")
    func spotlightIsSkippedWhenDisabled() async {
        let (mockDefaults, suiteName) = makeIsolatedDefaults()
        defer { mockDefaults.removePersistentDomain(forName: suiteName) }

        mockDefaults.set(false, forKey: AppGroup.spotlightEnabledKey)

        let writer = FakeWidgetSnapshotWriter()
        let indexer = FakeSpotlightIndexer()
        let rainUpdater = FakeRainActivityUpdater()
        let scheduler = SpyNotificationScheduler()
        let metrics = FakeFetchMetrics()

        let coordinator = WeatherRefreshCoordinator(
            widgetSnapshotWriter: writer,
            spotlightIndexer: indexer,
            rainActivityUpdater: rainUpdater,
            notificationScheduler: scheduler,
            fetchMetrics: metrics,
            defaults: mockDefaults
        )

        let weather = MockWeatherRepository.makeGhaziabadWeather()
        await coordinator.handleSuccessfulRefresh(weather)

        // Spotlight was skipped
        #expect(indexer.indexedWeathers.isEmpty)

        // All other side effects ran
        #expect(writer.savedSnapshots.count == 1)
        #expect(writer.reloadCount == 1)
        #expect(rainUpdater.updateCalls.count == 1)
        #expect(scheduler.handleRefreshCalls.count == 1)
        #expect(metrics.recordFetchCount == 1)
    }

    private func makeFallbackWeather() -> Weather {
        let b = MockWeatherRepository.makeGhaziabadWeather()
        return Weather(
            cityName: b.cityName, locationSubtitle: b.locationSubtitle,
            temperature: b.temperature, condition: b.condition,
            highTemperature: b.highTemperature, lowTemperature: b.lowTemperature,
            feelsLike: b.feelsLike, weatherSymbolName: b.weatherSymbolName,
            description: b.description, humidity: b.humidity, dewPoint: b.dewPoint,
            windSpeed: b.windSpeed, windDirection: b.windDirection,
            precipitationChance: b.precipitationChance, uvIndex: b.uvIndex,
            uvDescription: b.uvDescription, visibility: b.visibility,
            visibilityDescription: b.visibilityDescription, pressure: b.pressure,
            pressureTrend: b.pressureTrend, alert: b.alert,
            hourlyForecast: b.hourlyForecast, dailyForecast: b.dailyForecast,
            rainWindow: b.rainWindow, warmingInsight: b.warmingInsight,
            chanceOfRain: b.chanceOfRain, sunrise: b.sunrise, sunset: b.sunset,
            fetchTimestamp: b.fetchTimestamp, isCached: b.isCached,
            locationStatus: .denied
        )
    }

    @Test("HomeViewModel skips coordinator side effects for fallback or non-home browsed cities")
    func homeViewModelSkipsSideEffectsForFallbackAndBrowsedCities() async {
        let (mockDefaults, suiteName) = makeIsolatedDefaults()
        defer { mockDefaults.removePersistentDomain(forName: suiteName) }

        let writer = FakeWidgetSnapshotWriter()
        let indexer = FakeSpotlightIndexer()
        let rainUpdater = FakeRainActivityUpdater()
        let scheduler = SpyNotificationScheduler()
        let metrics = FakeFetchMetrics()
        let coordinator = WeatherRefreshCoordinator(
            widgetSnapshotWriter: writer, spotlightIndexer: indexer,
            rainActivityUpdater: rainUpdater, notificationScheduler: scheduler,
            fetchMetrics: metrics, defaults: mockDefaults
        )
        let repo = MockWeatherRepository(mockWeather: makeFallbackWeather(), delayNanoseconds: 0)
        let vm = HomeViewModel(
            getWeatherUseCase: GetWeatherUseCase(repository: repo),
            refreshCoordinator: coordinator,
            locationsManager: SavedLocationsManager(defaults: mockDefaults),
            defaults: mockDefaults
        )

        await vm.loadWeather(force: true)
        #expect(writer.savedSnapshots.isEmpty)
        #expect(scheduler.handleRefreshCalls.isEmpty)
        #expect(rainUpdater.updateCalls.isEmpty)
    }
}
