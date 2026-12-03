import Testing
import Foundation
import CoreLocation
@testable import Upthere

@Suite("HomeViewModel Concurrency & Caching Tests")
@MainActor
struct HomeViewModelConcurrencyTests {

    @Test("Old API response arrives after newer response preserves active state")
    func oldApiResponseArrivesAfterNewer() async {
        let repo = MockWeatherRepository()
        let useCase = GetWeatherUseCase(repository: repo)
        let vm = HomeViewModel(getWeatherUseCase: useCase)

        let task1 = Task { await vm.loadWeather(force: true) }
        let task2 = Task { await vm.loadWeather(force: true) }
        _ = await (task1.value, task2.value)

        #expect(vm.state != .idle)
    }

    @Test("User changes city during a request selects the newest city")
    func userChangesCityDuringRequest() async {
        let (mockDefaults, suiteName) = makeIsolatedDefaults()
        defer { mockDefaults.removePersistentDomain(forName: suiteName) }

        let locManager = SavedLocationsManager(defaults: mockDefaults)
        let repo = MockWeatherRepository()
        let useCase = GetWeatherUseCase(repository: repo)
        let vm = HomeViewModel(getWeatherUseCase: useCase, locationsManager: locManager)

        let cityA = SavedLocation(
            cityName: "Tokyo", regionName: "Japan", condition: "Rain",
            isCurrentLocation: false, latitude: 35.6762, longitude: 139.6503
        )
        let cityB = SavedLocation(
            cityName: "Paris", regionName: "France", condition: "Clear",
            isCurrentLocation: false, latitude: 48.8566, longitude: 2.3522
        )

        locManager.addLocation(cityA)
        locManager.addLocation(cityB)

        vm.selectLocation(cityA)
        vm.selectLocation(cityB)

        let deadline = Date().addingTimeInterval(1.0)
        while vm.selectedLocation?.cityName != "Paris" && Date() < deadline {
            try? await Task.sleep(nanoseconds: 1_000_000)
        }

        #expect(vm.selectedLocation?.cityName == "Paris")
    }

    @Test("Refresh failure preserves valid weather and shows banner")
    func refreshFailurePreservesValidData() async {
        let repo = MockWeatherRepository()
        let useCase = GetWeatherUseCase(repository: repo)
        let vm = HomeViewModel(getWeatherUseCase: useCase)

        await vm.loadWeather()
        guard case .loaded(let initialWeather, _) = vm.state else {
            Issue.record("Initial load failed")
            return
        }

        repo.errorToThrow = WeatherServiceError.offline
        await vm.refreshWeather()

        guard case .loaded(let weatherAfterFailure, let banner) = vm.state else {
            Issue.record("Did not preserve state")
            return
        }
        #expect(weatherAfterFailure.cityName == initialWeather.cityName)
        guard case .refreshFailed = banner else {
            Issue.record("Expected refreshFailed banner")
            return
        }
    }

    @Test("Rapid refreshes are debounced")
    func rapidRefreshesDebounced() async {
        let repo = MockWeatherRepository()
        let useCase = GetWeatherUseCase(repository: repo)
        let vm = HomeViewModel(getWeatherUseCase: useCase)

        await withTaskGroup(of: Void.self) { group in
            for _ in 0..<10 {
                group.addTask {
                    await vm.loadWeather(force: false)
                }
            }
        }

        #expect(repo.fetchCallCount <= 2)
    }

    @Test("Tab switch avoids refetching when weather data is fresh")
    func tabSwitchAvoidsRefetchingWhenFresh() async {
        let repo = MockWeatherRepository()
        let useCase = GetWeatherUseCase(repository: repo)
        let vm = HomeViewModel(getWeatherUseCase: useCase)

        await vm.loadWeather()
        let countAfterFirstLoad = repo.fetchCallCount
        #expect(countAfterFirstLoad >= 1)

        await vm.loadWeather(force: false)
        #expect(repo.fetchCallCount == countAfterFirstLoad, "Subsequent visit to Home must not refetch fresh data")
    }

    @Test("Pull-to-refresh preserves displayed weather")
    func pullToRefreshPreservesDisplayedWeather() async {
        let repo = MockWeatherRepository()
        let useCase = GetWeatherUseCase(repository: repo)
        let vm = HomeViewModel(getWeatherUseCase: useCase)

        await vm.loadWeather()
        #expect(vm.displayedWeather != nil)

        let refreshTask = Task {
            await vm.refreshWeather()
        }
        #expect(vm.displayedWeather != nil)
        await refreshTask.value
        #expect(vm.displayedWeather != nil)
    }

    @Test("Tab switches cause zero repository fetches with counting mock")
    func tabSwitchesCauseZeroFetches() async {
        let repo = MockWeatherRepository()
        let useCase = GetWeatherUseCase(repository: repo)
        let vm = HomeViewModel(getWeatherUseCase: useCase)

        await vm.loadWeather()
        #expect(repo.fetchCallCount == 1, "Initial load must call repository once")

        await vm.loadWeather(force: false)
        await vm.loadWeather(force: false)
        await vm.loadWeather(force: false)
        await vm.loadWeather(force: false)

        #expect(repo.fetchCallCount == 1, "Switching tabs must make zero additional repository fetches")
    }

    @Test("A stale response is dropped when a newer request starts")
    func staleResponseIsDropped() async throws {
        let (mockDefaults, suiteName) = makeIsolatedDefaults()
        defer { mockDefaults.removePersistentDomain(forName: suiteName) }

        let locManager = SavedLocationsManager(defaults: mockDefaults)
        let repo = MockWeatherRepository()
        let useCase = GetWeatherUseCase(repository: repo)
        let vm = HomeViewModel(getWeatherUseCase: useCase, locationsManager: locManager)

        repo.delayNanoseconds = 30_000_000

        let cityA = SavedLocation(
            cityName: "CityA", regionName: "RegionA", condition: "Cloudy",
            isCurrentLocation: false, latitude: 10, longitude: 20
        )
        let cityB = SavedLocation(
            cityName: "CityB", regionName: "RegionB", condition: "Sunny",
            isCurrentLocation: false, latitude: 30, longitude: 40
        )
        locManager.addLocation(cityA)
        locManager.addLocation(cityB)

        vm.selectLocation(cityA)
        try? await Task.sleep(nanoseconds: 5_000_000)

        repo.delayNanoseconds = 0
        vm.selectLocation(cityB)

        let deadline = Date().addingTimeInterval(1.0)
        while repo.fetchCallCount < 2 && Date() < deadline {
            try? await Task.sleep(nanoseconds: 2_000_000)
        }
        await Task.yield()

        #expect(vm.displayedWeather?.cityName == "CityB", "Stale response from request A must be dropped and CityB preserved")
    }

    @Test("A refresh failure keeps the old data on screen and clears isRefreshing")
    func refreshFailureKeepsOldData() async {
        let repo = MockWeatherRepository()
        let useCase = GetWeatherUseCase(repository: repo)
        let vm = HomeViewModel(getWeatherUseCase: useCase)

        await vm.loadWeather()
        guard let initialWeather = vm.displayedWeather else {
            Issue.record("Initial weather load failed")
            return
        }
        #expect(!vm.isRefreshing)

        repo.errorToThrow = WeatherServiceError.offline
        await vm.refreshWeather()

        #expect(!vm.isRefreshing, "isRefreshing flag must reset to false after failure")
        #expect(vm.displayedWeather?.cityName == initialWeather.cityName, "Previous weather must stay on screen")
        if case .loaded(_, let banner) = vm.state {
            #expect(banner == .refreshFailed(reason: WeatherServiceError.offline.localizedDescription))
        } else {
            Issue.record("State should be .loaded with refreshFailed banner")
        }
    }

    @Test("HomeViewModel distinguishes current location vs selected city")
    func homeViewModelCurrentLocationFlag() {
        let (mockDefaults, suiteName) = makeIsolatedDefaults()
        defer { mockDefaults.removePersistentDomain(forName: suiteName) }

        let locManager = SavedLocationsManager(defaults: mockDefaults)
        let repo = MockWeatherRepository()
        let useCase = GetWeatherUseCase(repository: repo)
        let vm = HomeViewModel(getWeatherUseCase: useCase, locationsManager: locManager)

        #expect(vm.isCurrentLocation, "Default selection without selectedLocation is current location")

        let city = SavedLocation(
            cityName: "Paris", regionName: "France", condition: "Sunny",
            isCurrentLocation: false, latitude: 48.8566, longitude: 2.3522
        )
        locManager.addLocation(city)
        vm.selectLocation(city)
        #expect(!vm.isCurrentLocation, "Selected pinned city is not current location")

        vm.selectLocation(nil)
        #expect(vm.isCurrentLocation, "Nil selected location returns to current location")
    }

    @Test("Reverse geocoder that never returns allows weather to load with Current Location")
    func fakeGeocoderNeverReturnsLoadsCurrentLocation() async {
        let (mockDefaults, suiteName) = makeIsolatedDefaults()
        defer { mockDefaults.removePersistentDomain(forName: suiteName) }

        let fakeManager = FakeLocationManager()
        let sleeper = ManualSleeper()
        let locationService = LocationService(
            manager: fakeManager,
            isLocationServicesEnabledProvider: { true },
            timeoutSleep: { try await sleeper.sleep($0) },
            geocodeTimeout: .seconds(5),
            geocoder: FakeHangingGeocoder()
        )

        let testLocation = CLLocation(latitude: 10.1234, longitude: 20.5678)
        fakeManager.onRequestLocation = { [weak locationService] in
            locationService?.locationManager(CLLocationManager(), didUpdateLocations: [testLocation])
        }

        let vm = HomeViewModel(
            getWeatherUseCase: GetWeatherUseCase(repository: MockWeatherRepository()),
            locationsManager: SavedLocationsManager(defaults: mockDefaults),
            locationService: locationService,
            defaults: mockDefaults
        )
        await vm.loadWeather(force: true)

        guard case .loaded(let weather, _) = vm.state else {
            Issue.record("Expected state to be .loaded, but was \(vm.state)")
            return
        }
        #expect(weather.cityName == "Current Location")
        #expect(vm.displayedWeather?.cityName == "Current Location")
    }

    @Test("When reverse geocoding succeeds later, displayed name updates without refetching weather")
    func geocodeSucceedingLaterUpdatesDisplayedNameWithoutRefetching() async {
        let (mockDefaults, suiteName) = makeIsolatedDefaults()
        defer { mockDefaults.removePersistentDomain(forName: suiteName) }

        let delayedGeocoder = DelayedGeocoder()
        let fakeManager = FakeLocationManager()
        let locationService = LocationService(
            manager: fakeManager,
            isLocationServicesEnabledProvider: { true },
            geocodeTimeout: .seconds(5),
            geocoder: delayedGeocoder
        )

        let testLocation = CLLocation(latitude: 10.1234, longitude: 20.5678)
        fakeManager.onRequestLocation = { [weak locationService] in
            locationService?.locationManager(CLLocationManager(), didUpdateLocations: [testLocation])
        }

        let repo = MockWeatherRepository()
        let vm = HomeViewModel(
            getWeatherUseCase: GetWeatherUseCase(repository: repo),
            locationsManager: SavedLocationsManager(defaults: mockDefaults),
            locationService: locationService,
            defaults: mockDefaults
        )
        await vm.loadWeather(force: true)

        #expect(vm.displayedWeather?.cityName == "Current Location")
        let fetchCountBefore = repo.fetchCallCount

        delayedGeocoder.resolve(with: "Honolulu")
        for _ in 0..<50 {
            if vm.displayedWeather?.cityName == "Honolulu" { break }
            try? await Task.sleep(nanoseconds: 10_000_000)
        }

        #expect(vm.displayedWeather?.cityName == "Honolulu")
        #expect(repo.fetchCallCount == fetchCountBefore, "Must not refetch weather when geocoding updates displayed name")
    }
}

